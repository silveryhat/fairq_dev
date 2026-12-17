import Foundation

/// Clock abstraction enabling deterministic unit tests for lockouts, Daily Interactive Lock,
/// and clock-tampering clamping.
public protocol ClockProviding: Sendable {
    var nowWallClock: Date { get }
    var monotonicUptimeSeconds: TimeInterval { get }
    var bootSessionId: String { get }
    func todayLocalDateString(timeZone: TimeZone) -> String
}

public extension ClockProviding {
    func todayLocalDateString(timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day], from: nowWallClock)
        return String(format: "%04d-%02d-%02d", comps.year ?? 1970, comps.month ?? 1, comps.day ?? 1)
    }
}

public final class SystemClock: ClockProviding, @unchecked Sendable {
    public static let processBootSessionId = UUID().uuidString

    public init() {}

    public var nowWallClock: Date { Date() }
    public var monotonicUptimeSeconds: TimeInterval { ProcessInfo.processInfo.systemUptime }
    public var bootSessionId: String { Self.processBootSessionId }
}
