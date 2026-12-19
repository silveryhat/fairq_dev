import Combine
import CoreImage
import Foundation
import Network
import SwiftUI
import UIKit

/// MainActor coordinator governing the local Wi-Fi Live Queue Display lifecycle,
/// paid-tier viewer caps (Standard: 2, Pro: 5), screen-awake policy, Wi-Fi IP tracking,
/// foreground auto-restart, and native QR code generation.
@MainActor
public final class LiveDisplayManager: ObservableObject {
    // MARK: - TEMPORARY QA TESTING BYPASS (REMOVE BEFORE APP STORE RELEASE)
    // TODO(PRE-RELEASE REMOVE): Delete `qaUnlockBypassEnabled` and all references below
    // before App Store / TestFlight production release so Live Queue Display is strictly
    // gated to Standard (2 viewers) & Pro (5 viewers) with screen-awake acknowledgement.
    public static let qaUnlockBypassEnabled: Bool = true
    public static let qaBypassViewerCap: Int = 5

    private enum StorageKeys {
        static let enabled = "fairq.live_display.enabled"
        static let mode = "fairq.live_display.mode"
        static let awakeAcknowledged = "fairq.live_display.awake_acknowledged"
    }

    @Published public var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: StorageKeys.enabled)
            reconcileServerState()
        }
    }

    @Published public var displayMode: LiveDisplayMode {
        didSet {
            defaults.set(displayMode.rawValue, forKey: StorageKeys.mode)
            pushSnapshotNow()
        }
    }

    @Published public var hasAcknowledgedScreenAwake: Bool {
        didSet {
            defaults.set(hasAcknowledgedScreenAwake, forKey: StorageKeys.awakeAcknowledged)
            if !isQABypassActive && !hasAcknowledgedScreenAwake && isEnabled {
                isEnabled = false
            }
        }
    }

    @Published public private(set) var status: LiveDisplayStatus = .disabled
    @Published public private(set) var connectedViewerCount: Int = 0
    @Published public private(set) var currentTier: SubscriptionTier = .free
    @Published public private(set) var localIPAddress: String?
    @Published public private(set) var activePort: UInt16 = LiveDisplayHTTPServer.preferredPort
    @Published public private(set) var sessionToken: String

    /// Whether the app is currently on the real `.liveQueue` route (true even when Owner Hub / Tech Portal sheets are open over it).
    @Published public var isLiveQueueRouteActive: Bool = false {
        didSet {
            reconcileServerState()
        }
    }

    public let registry: LiveDisplayViewerRegistry
    private let server: LiveDisplayHTTPServer
    private let defaults: UserDefaults
    private let enableSystemSideEffects: Bool
    /// TODO(PRE-RELEASE REMOVE): Temporary QA bypass flag allowing Live Queue Display on Free tier.
    public let isQABypassActive: Bool
    private let ipAddressProvider: () -> String?

    private weak var liveQueue: LiveQueueViewModel?
    private weak var ownerHub: OwnerHubViewModel?
    private weak var localization: LocalizationManager?

    private var cancellables: Set<AnyCancellable> = []
    private var snapshotDebounceTask: Task<Void, Never>?
    private var pathMonitor: NWPathMonitor?
    private let pathMonitorQueue = DispatchQueue(label: "com.fairq.livedisplay.pathmonitor")
    private var isAppForeground: Bool = true
    private var isServerListening: Bool = false

    public init(
        liveQueue: LiveQueueViewModel,
        ownerHub: OwnerHubViewModel,
        localization: LocalizationManager,
        defaults: UserDefaults = .standard,
        bundle: Bundle = .main,
        enableSystemSideEffects: Bool = true,
        qaBypassEnabled: Bool = LiveDisplayManager.qaUnlockBypassEnabled,
        ipAddressProvider: @escaping () -> String? = LiveDisplayNetworkInfo.localWiFiIPv4Address
    ) {
        self.liveQueue = liveQueue
        self.ownerHub = ownerHub
        self.localization = localization
        self.defaults = defaults
        self.enableSystemSideEffects = enableSystemSideEffects
        self.isQABypassActive = qaBypassEnabled
        self.ipAddressProvider = ipAddressProvider

        let initialTier = ownerHub.entitlementState.currentTier
        let savedEnabled = defaults.bool(forKey: StorageKeys.enabled)
        let savedAwakeAck = defaults.bool(forKey: StorageKeys.awakeAcknowledged)
        let savedMode = defaults.string(forKey: StorageKeys.mode)
            .flatMap(LiveDisplayMode.init(rawValue:)) ?? .floorAndRoster

        let effectiveCap = qaBypassEnabled ? max(initialTier.liveDisplayViewerCap, Self.qaBypassViewerCap) : initialTier.liveDisplayViewerCap
        let token = LiveDisplayViewerRegistry.generateToken()
        let reg = LiveDisplayViewerRegistry(maxViewers: effectiveCap, sessionToken: token)

        self.registry = reg
        self.server = LiveDisplayHTTPServer(registry: reg, bundle: bundle)
        self.sessionToken = token
        self.currentTier = initialTier
        self.displayMode = savedMode
        self.hasAcknowledgedScreenAwake = savedAwakeAck
        self.isEnabled = savedEnabled && (qaBypassEnabled || (savedAwakeAck && initialTier.supportsLiveDisplay))
        self.localIPAddress = ipAddressProvider()

        configureServerCallbacks()
        observeDependencies(liveQueue: liveQueue, ownerHub: ownerHub, localization: localization)
        if enableSystemSideEffects {
            observeSystemLifecycle()
            startNetworkMonitor()
        }
        pushSnapshotNow()
    }

    deinit {
        pathMonitor?.cancel()
        snapshotDebounceTask?.cancel()
    }

    // MARK: - Computed Entitlement & Display Properties

    public var viewerLimit: Int {
        if isQABypassActive {
            return max(currentTier.liveDisplayViewerCap, Self.qaBypassViewerCap)
        }
        return currentTier.liveDisplayViewerCap
    }

    public var isFeatureUnlocked: Bool {
        isQABypassActive || currentTier.supportsLiveDisplay
    }

    /// Bottom-bar "Live Queue Display" button is hidden on Free tier and whenever the feature is toggled off.
    public var shouldShowBottomBarButton: Bool {
        if isQABypassActive {
            return isEnabled
        }
        return isFeatureUnlocked && isEnabled && hasAcknowledgedScreenAwake
    }

    public var isAtViewerLimit: Bool {
        viewerLimit > 0 && connectedViewerCount >= viewerLimit
    }

    public var canUpgradeToProForMoreViewers: Bool {
        currentTier == .standard
    }

    /// Full local URL encoded in the QR code (`http://<wifi-ip>:<port>/?k=<token>`), or `nil` if not running / no Wi-Fi.
    public var displayURL: String? {
        guard case .running(let url, _) = status else { return nil }
        return url
    }

    public var isDailyLocked: Bool {
        guard let shift = liveQueue?.shiftState else { return false }
        return shift.lastUnlockedDate != shift.shiftDate
    }

    // MARK: - Owner Controls

    /// Enables or disables Live Queue Display. Returns `false` if blocked by Free tier or missing screen-awake acknowledgement.
    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Bool {
        if enabled && !isQABypassActive {
            guard isFeatureUnlocked, hasAcknowledgedScreenAwake else {
                return false
            }
        }
        isEnabled = enabled
        return true
    }

    /// Disconnects all active viewers and rotates the QR session token so old QR links stop working.
    public func disconnectAllAndRotateQR() {
        let result = registry.rotateTokenAndDisconnectAll()
        sessionToken = result.newToken
        server.disconnect(connectionIds: result.disconnectedIds, notifyUnauthorized: true)
        connectedViewerCount = registry.activeViewerCount
        updateRunningURLIfNeeded()
        pushSnapshotNow()
    }

    /// Re-checks the device's Wi-Fi IP address and refreshes server state (e.g., when opening the QR modal).
    public func refreshNetworkAndStatus() {
        localIPAddress = ipAddressProvider()
        reconcileServerState()
        pushSnapshotNow()
    }

    /// Generates a crisp native QR code `UIImage` for the active `displayURL` using CoreImage (`CIQRCodeGenerator`).
    public func makeQRCodeImage(dimension: CGFloat = 240) -> UIImage? {
        guard let urlString = displayURL, let data = urlString.data(using: .utf8) else {
            return nil
        }
        return Self.generateQRCode(from: data, targetDimension: dimension)
    }

    public static func generateQRCode(from data: Data, targetDimension: CGFloat = 240) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let outputImage = filter.outputImage else { return nil }

        let extent = outputImage.extent
        guard extent.width > 0, extent.height > 0 else { return nil }
        let scale = max(1, floor(targetDimension / max(extent.width, extent.height)))
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let context = CIContext(options: nil)
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    // MARK: - Server & Entitlement Reconciliation

    public func handleTierChange(to newTier: SubscriptionTier) {
        currentTier = newTier
        let effectiveCap = viewerLimit
        let droppedIds = registry.updateLimit(effectiveCap)
        if !droppedIds.isEmpty {
            server.disconnect(connectionIds: droppedIds, notifyUnauthorized: !isFeatureUnlocked)
            connectedViewerCount = registry.activeViewerCount
        }
        if !isFeatureUnlocked && isEnabled {
            isEnabled = false
        } else {
            reconcileServerState()
        }
    }

    public func reconcileServerState() {
        let canRunWithPolicy = isQABypassActive
            ? isEnabled
            : (isFeatureUnlocked && isEnabled && hasAcknowledgedScreenAwake)
        let shouldRun = canRunWithPolicy
            && isLiveQueueRouteActive
            && isAppForeground

        guard shouldRun else {
            if isServerListening {
                isServerListening = false
                server.stop()
            }
            connectedViewerCount = 0
            status = .disabled
            updateIdleTimerPolicy()
            return
        }

        let ip = ipAddressProvider()
        localIPAddress = ip
        guard let ip, !ip.isEmpty else {
            if isServerListening {
                isServerListening = false
                server.stop()
            }
            connectedViewerCount = 0
            status = .waitingForWifi
            updateIdleTimerPolicy()
            return
        }

        if !isServerListening {
            isServerListening = true
            pushSnapshotNow()
            if enableSystemSideEffects {
                server.start(preferredPort: activePort)
            } else {
                status = .running(url: makeURLString(ip: ip, port: activePort, token: sessionToken), port: activePort)
            }
        } else {
            status = .running(url: makeURLString(ip: ip, port: activePort, token: sessionToken), port: activePort)
        }
        updateIdleTimerPolicy()
    }

    private func updateRunningURLIfNeeded() {
        guard isServerListening, let ip = localIPAddress, !ip.isEmpty else { return }
        status = .running(url: makeURLString(ip: ip, port: activePort, token: sessionToken), port: activePort)
    }

    private func makeURLString(ip: String, port: UInt16, token: String) -> String {
        "http://\(ip):\(port)/?k=\(token)"
    }

    private func updateIdleTimerPolicy() {
        guard enableSystemSideEffects else { return }
        let canKeepAwake = isQABypassActive
            ? isEnabled
            : (isFeatureUnlocked && isEnabled && hasAcknowledgedScreenAwake)
        let keepAwake = canKeepAwake
            && isLiveQueueRouteActive
            && isAppForeground
            && status.isRunning
            && !isDailyLocked
        UIApplication.shared.isIdleTimerDisabled = keepAwake
    }

    // MARK: - Snapshot Sync

    public func scheduleSnapshotPush() {
        snapshotDebounceTask?.cancel()
        snapshotDebounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }
            self?.pushSnapshotNow()
        }
    }

    public func pushSnapshotNow() {
        guard let liveQueue, let localization else { return }
        let snapshot = LiveDisplayPrivacy.buildSnapshot(
            salonName: liveQueue.salonName,
            shiftState: liveQueue.shiftState,
            stationMap: liveQueue.stationMap,
            renderMode: liveQueue.renderMode,
            seasonalTheme: liveQueue.seasonalTheme,
            floorTileStyle: liveQueue.floorTileStyle,
            wallSlatStyle: liveQueue.wallSlatStyle,
            ongDiaAltarStyle: liveQueue.ongDiaAltarStyle,
            waterFountainStyle: liveQueue.waterFountainStyle,
            tapReactionByTechId: liveQueue.tapReactionByTechId,
            displayMode: displayMode,
            interfaceTheme: FairQThemeManager.shared.currentTheme,
            localization: localization
        )
        server.updateSnapshot(snapshot)
        updateIdleTimerPolicy()
    }

    // MARK: - Observers

    private func configureServerCallbacks() {
        server.onListenerReady = { [weak self] boundPort in
            guard let self else { return }
            self.activePort = boundPort
            if let ip = self.ipAddressProvider(), !ip.isEmpty {
                self.localIPAddress = ip
                self.status = .running(url: self.makeURLString(ip: ip, port: boundPort, token: self.sessionToken), port: boundPort)
            } else {
                self.status = .waitingForWifi
            }
            self.updateIdleTimerPolicy()
        }
        server.onListenerFailed = { [weak self] message in
            guard let self else { return }
            self.isServerListening = false
            self.status = .failed(message)
            self.updateIdleTimerPolicy()
        }
        server.onViewerCountChanged = { [weak self] count in
            self?.connectedViewerCount = count
        }
    }

    private func observeDependencies(
        liveQueue: LiveQueueViewModel,
        ownerHub: OwnerHubViewModel,
        localization: LocalizationManager
    ) {
        liveQueue.objectWillChange
            .sink { [weak self] _ in
                self?.scheduleSnapshotPush()
            }
            .store(in: &cancellables)

        ownerHub.$entitlementState
            .map(\.currentTier)
            .removeDuplicates()
            .sink { [weak self] tier in
                self?.handleTierChange(to: tier)
            }
            .store(in: &cancellables)

        localization.$language
            .sink { [weak self] _ in
                self?.scheduleSnapshotPush()
            }
            .store(in: &cancellables)

        FairQThemeManager.shared.$currentTheme
            .sink { [weak self] _ in
                self?.scheduleSnapshotPush()
            }
            .store(in: &cancellables)
    }

    private func observeSystemLifecycle() {
        NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
            .sink { [weak self] _ in
                guard let self else { return }
                self.isAppForeground = false
                self.reconcileServerState()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                guard let self else { return }
                self.isAppForeground = true
                self.localIPAddress = self.ipAddressProvider()
                self.reconcileServerState()
                self.pushSnapshotNow()
            }
            .store(in: &cancellables)
    }

    private func startNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let newIP = self.ipAddressProvider()
                if newIP != self.localIPAddress || !self.status.isRunning {
                    self.localIPAddress = newIP
                    self.reconcileServerState()
                }
            }
        }
        monitor.start(queue: pathMonitorQueue)
        self.pathMonitor = monitor
    }
}
