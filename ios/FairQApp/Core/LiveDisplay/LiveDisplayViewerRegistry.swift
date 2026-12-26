import Foundation

/// Outcome of attempting to acquire a live SSE viewing slot.
public enum ViewerSlotAcquireResult: Equatable, Sendable {
    /// Slot granted; if `replacedConnectionId` is non-nil, the caller should close that stale socket
    /// (e.g., same device refreshed the browser tab).
    case granted(replacedConnectionId: UUID?)
    /// Plan viewer cap reached (Standard: 2, Pro: 5).
    case limitReached(active: Int, limit: Int)
    /// Missing or mismatched QR session token.
    case unauthorized
}

/// Thread-safe registry enforcing paid-plan concurrent viewer caps (`Standard`: 2, `Pro`: 5, `Free`: 0)
/// while allowing the same viewing device (`deviceId`) to refresh cleanly without losing its slot.
public final class LiveDisplayViewerRegistry: @unchecked Sendable {
    public struct ActiveSlot: Equatable, Sendable {
        public let connectionId: UUID
        public let deviceId: String
        public let connectedAt: Date
    }

    private let lock = NSLock()
    private var _maxViewers: Int
    private var _sessionToken: String
    private var slotsByDeviceId: [String: ActiveSlot] = [:]
    private var deviceIdByConnectionId: [UUID: String] = [:]

    public init(maxViewers: Int = 0, sessionToken: String = LiveDisplayViewerRegistry.generateToken()) {
        self._maxViewers = max(0, maxViewers)
        self._sessionToken = sessionToken
    }

    public static func generateToken(length: Int = 8) -> String {
        // Unambiguous uppercase alphanumeric alphabet (excludes 0/O, 1/I/L for easy TV typing if needed)
        let alphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")
        var rng = SystemRandomNumberGenerator()
        return String((0..<max(6, length)).map { _ in alphabet[Int.random(in: 0..<alphabet.count, using: &rng)] })
    }

    public var maxViewers: Int {
        lock.lock()
        defer { lock.unlock() }
        return _maxViewers
    }

    public var sessionToken: String {
        lock.lock()
        defer { lock.unlock() }
        return _sessionToken
    }

    public var activeViewerCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return slotsByDeviceId.count
    }

    public func validateToken(_ candidate: String?) -> Bool {
        guard let candidate, !candidate.isEmpty else { return false }
        lock.lock()
        let expected = _sessionToken
        lock.unlock()
        return constantTimeEquals(candidate, expected)
    }

    /// Returns true if `deviceId` currently holds an active SSE viewer slot.
    public func hasActiveSlot(deviceId: String) -> Bool {
        guard let normalized = Self.sanitizeDeviceId(deviceId) else { return false }
        lock.lock()
        defer { lock.unlock() }
        return slotsByDeviceId[normalized] != nil
    }

    public static func sanitizeDeviceId(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let filtered = trimmed.unicodeScalars.filter { scalar in
            (scalar.value >= 0x30 && scalar.value <= 0x39) || // 0-9
            (scalar.value >= 0x41 && scalar.value <= 0x5A) || // A-Z
            (scalar.value >= 0x61 && scalar.value <= 0x7A) || // a-z
            scalar == "-" || scalar == "_"
        }
        let clean = String(String.UnicodeScalarView(filtered).prefix(64))
        return clean.isEmpty ? nil : clean
    }

    public func acquireSlot(
        token: String?,
        deviceId: String,
        connectionId: UUID,
        now: Date = Date()
    ) -> ViewerSlotAcquireResult {
        lock.lock()
        defer { lock.unlock() }

        guard let token, !token.isEmpty, constantTimeEquals(token, _sessionToken) else {
            return .unauthorized
        }
        guard _maxViewers > 0 else {
            return .limitReached(active: 0, limit: 0)
        }

        let effectiveDeviceId = Self.sanitizeDeviceId(deviceId) ?? connectionId.uuidString

        // Same device reconnecting / refreshing replaces its existing slot seamlessly.
        if let existing = slotsByDeviceId[effectiveDeviceId] {
            deviceIdByConnectionId.removeValue(forKey: existing.connectionId)
            slotsByDeviceId[effectiveDeviceId] = ActiveSlot(
                connectionId: connectionId,
                deviceId: effectiveDeviceId,
                connectedAt: now
            )
            deviceIdByConnectionId[connectionId] = effectiveDeviceId
            return .granted(replacedConnectionId: existing.connectionId)
        }

        if slotsByDeviceId.count >= _maxViewers {
            return .limitReached(active: slotsByDeviceId.count, limit: _maxViewers)
        }

        slotsByDeviceId[effectiveDeviceId] = ActiveSlot(
            connectionId: connectionId,
            deviceId: effectiveDeviceId,
            connectedAt: now
        )
        deviceIdByConnectionId[connectionId] = effectiveDeviceId
        return .granted(replacedConnectionId: nil)
    }

    /// Releases the slot associated with `connectionId` if it is still the active connection for that device.
    @discardableResult
    public func releaseSlot(connectionId: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        guard let deviceId = deviceIdByConnectionId.removeValue(forKey: connectionId) else {
            return false
        }
        if slotsByDeviceId[deviceId]?.connectionId == connectionId {
            slotsByDeviceId.removeValue(forKey: deviceId)
            return true
        }
        return false
    }

    /// Updates the plan viewer cap (e.g., Pro 5 -> Standard 2 or Free 0).
    /// Returns any excess connection IDs (newest first) that must be immediately disconnected.
    public func updateLimit(_ newLimit: Int) -> [UUID] {
        lock.lock()
        defer { lock.unlock() }

        _maxViewers = max(0, newLimit)
        guard slotsByDeviceId.count > _maxViewers else { return [] }

        let sorted = slotsByDeviceId.values.sorted { $0.connectedAt < $1.connectedAt }
        let excessCount = sorted.count - _maxViewers
        let toDrop = sorted.suffix(excessCount)
        var droppedIds: [UUID] = []
        for slot in toDrop {
            slotsByDeviceId.removeValue(forKey: slot.deviceId)
            deviceIdByConnectionId.removeValue(forKey: slot.connectionId)
            droppedIds.append(slot.connectionId)
        }
        return droppedIds
    }

    /// Rotates the QR session token and clears every active slot, returning all connection IDs to disconnect.
    public func rotateTokenAndDisconnectAll() -> (newToken: String, disconnectedIds: [UUID]) {
        lock.lock()
        defer { lock.unlock() }

        let ids = slotsByDeviceId.values.map(\.connectionId)
        slotsByDeviceId.removeAll()
        deviceIdByConnectionId.removeAll()
        _sessionToken = Self.generateToken()
        return (_sessionToken, ids)
    }

    /// Clears all active slots without rotating the session token (e.g., temporary app background pause).
    public func clearAllSlotsWithoutRotatingToken() -> [UUID] {
        lock.lock()
        defer { lock.unlock() }

        let ids = slotsByDeviceId.values.map(\.connectionId)
        slotsByDeviceId.removeAll()
        deviceIdByConnectionId.removeAll()
        return ids
    }

    private func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let aBytes = Array(a.utf8)
        let bBytes = Array(b.utf8)
        guard aBytes.count == bBytes.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<aBytes.count {
            diff |= aBytes[i] ^ bBytes[i]
        }
        return diff == 0
    }
}
