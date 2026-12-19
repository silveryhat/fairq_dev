import Darwin
import Foundation
import Network

/// Parsed minimal HTTP/1.1 request line + query items for unit testing and server routing.
public struct LiveDisplayHTTPRequest: Equatable, Sendable {
    public let method: String
    public let path: String
    public let queryItems: [String: String]

    public static func parse(_ rawData: Data) -> LiveDisplayHTTPRequest? {
        guard let text = String(data: rawData, encoding: .utf8) ?? String(data: rawData, encoding: .isoLatin1),
              let firstLineEnd = text.range(of: "\r\n") ?? text.range(of: "\n") else {
            return nil
        }
        let requestLine = String(text[..<firstLineEnd.lowerBound])
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }

        let method = String(parts[0]).uppercased()
        let rawTarget = String(parts[1])

        guard let components = URLComponents(string: "http://localhost" + rawTarget) else {
            return nil
        }
        var queryMap: [String: String] = [:]
        for item in components.queryItems ?? [] {
            queryMap[item.name] = item.value ?? ""
        }
        return LiveDisplayHTTPRequest(
            method: method,
            path: components.path,
            queryItems: queryMap
        )
    }
}

/// Safe local Wi-Fi IPv4 discovery using POSIX `getifaddrs` (no external calls).
public enum LiveDisplayNetworkInfo {
    /// Returns the front-desk device's LAN Wi-Fi IPv4 address (`en0` preferred, skipping loopback & link-local `169.254.x.x`).
    public static func localWiFiIPv4Address() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var preferredEn0: String?
        var fallbackLan: String?

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            defer { ptr = current.pointee.ifa_next }
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, isRunning, !isLoopback,
                  let addr = current.pointee.ifa_addr,
                  addr.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            let name = String(cString: current.pointee.ifa_name)
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                addr,
                socklen_t(addr.pointee.sa_len),
                &hostname,
                socklen_t(hostname.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            guard result == 0 else { continue }
            let ip = String(cString: hostname)
            // Ignore link-local self-assigned addresses (169.254.x.x) and loopback
            if ip.hasPrefix("169.254.") || ip.hasPrefix("127.") || ip.isEmpty {
                continue
            }

            if name == "en0" {
                preferredEn0 = ip
                break
            } else if name.hasPrefix("en") && fallbackLan == nil {
                fallbackLan = ip
            }
        }

        return preferredEn0 ?? fallbackLan
    }
}

/// Pure-Swift, read-only local Wi-Fi HTTP + Server-Sent Events (SSE) server built on Apple `Network.framework`.
/// - Strictly rejects all non-GET/HEAD mutations (`405 Method Not Allowed`).
/// - Enforces QR session token validation & paid-plan concurrent viewer slot limits via `LiveDisplayViewerRegistry`.
/// - Serves only sandboxed bundle assets (`Assets/` PNG/JSON) and `NotoSans-Regular.ttf` with path-traversal protection.
public final class LiveDisplayHTTPServer: @unchecked Sendable {
    public static let preferredPort: UInt16 = 8484

    public let registry: LiveDisplayViewerRegistry
    private let bundle: Bundle
    private let queue = DispatchQueue(label: "com.fairq.livedisplay.http", qos: .userInitiated)
    private let jsonEncoder: JSONEncoder = {
        let enc = JSONEncoder()
        return enc
    }()

    private var listener: NWListener?
    private var sseConnections: [UUID: NWConnection] = [:]
    private var heartbeatTimer: DispatchSourceTimer?
    private var latestSnapshot: LiveDisplayStateSnapshot?
    private var latestSnapshotJSON: Data = Data("{}".utf8)
    private var isStarted: Bool = false

    public var onListenerReady: ((UInt16) -> Void)?
    public var onListenerFailed: ((String) -> Void)?
    public var onViewerCountChanged: ((Int) -> Void)?

    public init(registry: LiveDisplayViewerRegistry, bundle: Bundle = .main) {
        self.registry = registry
        self.bundle = bundle
    }

    public func updateSnapshot(_ snapshot: LiveDisplayStateSnapshot) {
        queue.async { [weak self] in
            guard let self else { return }
            self.latestSnapshot = snapshot
            if let data = try? self.jsonEncoder.encode(snapshot) {
                self.latestSnapshotJSON = data
                self.broadcastStateLocked(jsonData: data)
            }
        }
    }

    public func start(preferredPort: UInt16 = LiveDisplayHTTPServer.preferredPort) {
        queue.async { [weak self] in
            guard let self else { return }
            self.stopLocked(keepSlots: false)
            self.isStarted = true
            self.bindListenerLocked(port: NWEndpoint.Port(rawValue: preferredPort), allowFallbackToAny: true)
            self.startHeartbeatLocked()
        }
    }

    public func stop() {
        queue.async { [weak self] in
            self?.stopLocked(keepSlots: false)
        }
    }

    /// Immediately disconnects specific SSE viewer connections (e.g., on downgrade or token rotation).
    public func disconnect(connectionIds: [UUID], notifyUnauthorized: Bool = false) {
        guard !connectionIds.isEmpty else { return }
        queue.async { [weak self] in
            guard let self else { return }
            for id in connectionIds {
                guard let conn = self.sseConnections.removeValue(forKey: id) else { continue }
                if notifyUnauthorized {
                    let payload = Data("event: unauthorized\ndata: {}\n\n".utf8)
                    conn.send(content: payload, completion: .contentProcessed { _ in
                        conn.cancel()
                    })
                } else {
                    conn.cancel()
                }
            }
            self.notifyViewerCountLocked()
        }
    }

    /// Validates and resolves a requested `/assets/<relativePath>` safely inside the bundled `Assets/` directory.
    /// Exposed internally/publicly for deterministic path-traversal unit tests.
    public static func safeAssetURL(relativePath: String, assetsRootURL: URL) -> URL? {
        let trimmed = relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.hasPrefix("/"),
              !trimmed.contains(".."),
              !trimmed.contains("\\"),
              !trimmed.contains("\0") else {
            return nil
        }
        let canonicalRoot = assetsRootURL.standardizedFileURL
        let candidate = canonicalRoot.appendingPathComponent(trimmed).standardizedFileURL
        let rootPrefix = canonicalRoot.path.hasSuffix("/") ? canonicalRoot.path : (canonicalRoot.path + "/")
        guard candidate.path.hasPrefix(rootPrefix) else { return nil }

        let ext = candidate.pathExtension.lowercased()
        guard ext == "png" || ext == "json" else { return nil }
        guard FileManager.default.fileExists(atPath: candidate.path) else { return nil }
        return candidate
    }

    // MARK: - Listener Lifecycle (queue-confined)

    private func bindListenerLocked(port: NWEndpoint.Port?, allowFallbackToAny: Bool) {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true

        do {
            let newListener: NWListener
            if let port {
                newListener = try NWListener(using: params, on: port)
            } else {
                newListener = try NWListener(using: params)
            }
            self.listener = newListener

            newListener.stateUpdateHandler = { [weak self] state in
                guard let self, self.listener === newListener else { return }
                switch state {
                case .ready:
                    if let actualPort = newListener.port?.rawValue {
                        DispatchQueue.main.async {
                            self.onListenerReady?(actualPort)
                        }
                    }
                case .failed(let error):
                    if allowFallbackToAny && port != nil {
                        newListener.cancel()
                        self.listener = nil
                        self.bindListenerLocked(port: nil, allowFallbackToAny: false)
                    } else {
                        let msg = error.localizedDescription
                        DispatchQueue.main.async {
                            self.onListenerFailed?(msg)
                        }
                    }
                default:
                    break
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                self?.handleNewConnectionLocked(connection)
            }
            newListener.start(queue: queue)
        } catch {
            if allowFallbackToAny && port != nil {
                bindListenerLocked(port: nil, allowFallbackToAny: false)
            } else {
                let msg = error.localizedDescription
                DispatchQueue.main.async { [weak self] in
                    self?.onListenerFailed?(msg)
                }
            }
        }
    }

    private func stopLocked(keepSlots: Bool) {
        isStarted = false
        heartbeatTimer?.cancel()
        heartbeatTimer = nil

        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil

        for (_, conn) in sseConnections {
            conn.cancel()
        }
        sseConnections.removeAll()
        if !keepSlots {
            _ = registry.clearAllSlotsWithoutRotatingToken()
        }
        notifyViewerCountLocked()
    }

    private func startHeartbeatLocked() {
        heartbeatTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 15, repeating: 15)
        timer.setEventHandler { [weak self] in
            self?.sendHeartbeatLocked()
        }
        timer.resume()
        heartbeatTimer = timer
    }

    private func sendHeartbeatLocked() {
        guard !sseConnections.isEmpty else { return }
        let ping = Data(": keepalive\n\n".utf8)
        for (id, conn) in sseConnections {
            conn.send(content: ping, completion: .contentProcessed { [weak self] error in
                if error != nil {
                    self?.dropSSEConnectionLocked(id: id)
                }
            })
        }
    }

    private func broadcastStateLocked(jsonData: Data) {
        guard !sseConnections.isEmpty else { return }
        var frame = Data("event: state\ndata: ".utf8)
        frame.append(jsonData)
        frame.append(Data("\n\n".utf8))

        for (id, conn) in sseConnections {
            conn.send(content: frame, completion: .contentProcessed { [weak self] error in
                if error != nil {
                    self?.dropSSEConnectionLocked(id: id)
                }
            })
        }
    }

    private func dropSSEConnectionLocked(id: UUID) {
        if let conn = sseConnections.removeValue(forKey: id) {
            conn.cancel()
        }
        if registry.releaseSlot(connectionId: id) {
            notifyViewerCountLocked()
        }
    }

    private func notifyViewerCountLocked() {
        let count = registry.activeViewerCount
        DispatchQueue.main.async { [weak self] in
            self?.onViewerCountChanged?(count)
        }
    }

    // MARK: - HTTP Handling (queue-confined)

    private func handleNewConnectionLocked(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            if error != nil || (data == nil && isComplete) {
                connection.cancel()
                return
            }
            guard let raw = data, let request = LiveDisplayHTTPRequest.parse(raw) else {
                self.sendResponseAndClose(connection, status: "400 Bad Request", contentType: "text/plain; charset=utf-8", body: Data("Bad Request".utf8))
                return
            }
            self.routeRequestLocked(request, on: connection)
        }
    }

    private func routeRequestLocked(_ request: LiveDisplayHTTPRequest, on connection: NWConnection) {
        // Strictly read-only: block all non-GET/HEAD requests
        guard request.method == "GET" || request.method == "HEAD" else {
            sendResponseAndClose(
                connection,
                status: "405 Method Not Allowed",
                contentType: "text/plain; charset=utf-8",
                extraHeaders: ["Allow": "GET, HEAD"],
                body: Data("Read-only display server".utf8)
            )
            return
        }

        let token = request.queryItems["k"]
        let isHead = request.method == "HEAD"

        if request.path == "/events" {
            handleSSEStreamLocked(request: request, token: token, on: connection)
            return
        }

        // Token validation for all other routes
        guard registry.validateToken(token) else {
            let html = LiveDisplayHTMLTemplate.statusPageHTML(
                title: "QR Code Required",
                subtitle: "Please scan the active QR code displayed on the front-desk FairQ iPad.",
                icon: "🔑"
            )
            sendResponseAndClose(
                connection,
                status: "403 Forbidden",
                contentType: "text/html; charset=utf-8",
                body: isHead ? Data() : Data(html.utf8)
            )
            return
        }

        if request.path == "/" || request.path == "/index.html" {
            let salonName = latestSnapshot?.salonName ?? "FairQ"
            let lang = latestSnapshot?.language ?? "en"
            let html = LiveDisplayHTMLTemplate.viewerHTML(
                token: token ?? "",
                initialSalonName: salonName,
                language: lang
            )
            sendResponseAndClose(
                connection,
                status: "200 OK",
                contentType: "text/html; charset=utf-8",
                extraHeaders: [
                    "Cache-Control": "no-store",
                    "Content-Security-Policy": "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self'; frame-ancestors 'none';",
                    "X-Content-Type-Options": "nosniff",
                    "X-Frame-Options": "DENY",
                    "Referrer-Policy": "no-referrer"
                ],
                body: isHead ? Data() : Data(html.utf8)
            )
            return
        }

        if request.path == "/state" {
            sendResponseAndClose(
                connection,
                status: "200 OK",
                contentType: "application/json; charset=utf-8",
                extraHeaders: [
                    "Cache-Control": "no-store",
                    "X-Content-Type-Options": "nosniff"
                ],
                body: isHead ? Data() : latestSnapshotJSON
            )
            return
        }

        if request.path == "/font/NotoSans-Regular.ttf" {
            let fontURL = bundle.url(forResource: "NotoSans-Regular", withExtension: "ttf", subdirectory: "Fonts")
                ?? bundle.url(forResource: "NotoSans-Regular", withExtension: "ttf")
            if let fontURL, let data = try? Data(contentsOf: fontURL) {
                sendResponseAndClose(
                    connection,
                    status: "200 OK",
                    contentType: "font/ttf",
                    extraHeaders: ["Cache-Control": "public, max-age=86400"],
                    body: isHead ? Data() : data
                )
            } else {
                sendResponseAndClose(connection, status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8))
            }
            return
        }

        if request.path.hasPrefix("/assets/") {
            let relPath = String(request.path.dropFirst("/assets/".count))
            if let assetsRoot = bundle.url(forResource: "Assets", withExtension: nil),
               let safeURL = Self.safeAssetURL(relativePath: relPath, assetsRootURL: assetsRoot),
               let data = try? Data(contentsOf: safeURL) {
                let mime = safeURL.pathExtension.lowercased() == "json" ? "application/json; charset=utf-8" : "image/png"
                sendResponseAndClose(
                    connection,
                    status: "200 OK",
                    contentType: mime,
                    extraHeaders: [
                        "Cache-Control": "public, max-age=86400",
                        "X-Content-Type-Options": "nosniff"
                    ],
                    body: isHead ? Data() : data
                )
            } else {
                sendResponseAndClose(connection, status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8))
            }
            return
        }

        sendResponseAndClose(connection, status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8))
    }

    private func handleSSEStreamLocked(request: LiveDisplayHTTPRequest, token: String?, on connection: NWConnection) {
        let connectionId = UUID()
        let deviceId = request.queryItems["d"] ?? ""
        let acquire = registry.acquireSlot(token: token, deviceId: deviceId, connectionId: connectionId)

        let sseHeaders = [
            "HTTP/1.1 200 OK",
            "Content-Type: text/event-stream; charset=utf-8",
            "Cache-Control: no-cache, no-store",
            "Connection: keep-alive",
            "X-Content-Type-Options: nosniff"
        ].joined(separator: "\r\n") + "\r\n\r\n"

        switch acquire {
        case .unauthorized:
            let body = sseHeaders + "event: unauthorized\ndata: {}\n\n"
            connection.send(content: Data(body.utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })

        case .limitReached(let active, let limit):
            let strings = latestSnapshot?.strings ?? [:]
            let rawTitle = strings["limitTitle"] ?? "Viewer Limit Reached ({active}/{limit})"
            let title = rawTitle
                .replacingOccurrences(of: "{active}", with: "\(active)")
                .replacingOccurrences(of: "{limit}", with: "\(limit)")
            let subtitle = strings["limitSubtitle"] ?? "Maximum viewing devices are currently connected. Disconnect a device or upgrade on the front-desk iPad."
            let payloadDict: [String: Any] = [
                "active": active,
                "limit": limit,
                "title": title,
                "subtitle": subtitle
            ]
            let json = (try? JSONSerialization.data(withJSONObject: payloadDict)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
            let body = sseHeaders + "event: limit\ndata: \(json)\n\n"
            connection.send(content: Data(body.utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })

        case .granted(let replacedId):
            if let replacedId, let oldConn = sseConnections.removeValue(forKey: replacedId) {
                oldConn.cancel()
            }
            sseConnections[connectionId] = connection
            connection.stateUpdateHandler = { [weak self] state in
                switch state {
                case .failed, .cancelled:
                    self?.dropSSEConnectionLocked(id: connectionId)
                default:
                    break
                }
            }

            var initial = Data(sseHeaders.utf8)
            initial.append(Data("event: state\ndata: ".utf8))
            initial.append(latestSnapshotJSON)
            initial.append(Data("\n\n".utf8))

            connection.send(content: initial, completion: .contentProcessed { [weak self] error in
                if error != nil {
                    self?.dropSSEConnectionLocked(id: connectionId)
                }
            })
            notifyViewerCountLocked()
        }
    }

    private func sendResponseAndClose(
        _ connection: NWConnection,
        status: String,
        contentType: String,
        extraHeaders: [String: String] = [:],
        body: Data
    ) {
        var headerLines = [
            "HTTP/1.1 \(status)",
            "Content-Type: \(contentType)",
            "Content-Length: \(body.count)",
            "Connection: close"
        ]
        for (k, v) in extraHeaders {
            headerLines.append("\(k): \(v)")
        }
        var packet = Data((headerLines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        packet.append(body)
        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
