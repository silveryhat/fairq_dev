import Darwin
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
    /// OS-level boot session identifier (persists across app force-quits and changes only on OS reboot).
    public static let osBootSessionId: String = {
        var size: Int = 0
        if sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 {
            var buffer = [CChar](repeating: 0, count: size)
            if sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 {
                let uuid = String(cString: buffer).trimmingCharacters(in: .whitespacesAndNewlines)
                if !uuid.isEmpty {
                    return uuid
                }
            }
        }
        var bootTime = timeval()
        var len = MemoryLayout<timeval>.stride
        if sysctlbyname("kern.boottime", &bootTime, &len, nil, 0) == 0, bootTime.tv_sec > 0 {
            return "boottime-\(bootTime.tv_sec).\(bootTime.tv_usec)"
        }
        return UUID().uuidString
    }()

    /// Preserved alias pointing to `osBootSessionId`.
    public static let processBootSessionId: String = osBootSessionId

    private static let timebaseSecondsPerTick: Double = {
        var info = mach_timebase_info_data_t()
        let status = mach_timebase_info(&info)
        guard status == KERN_SUCCESS, info.denom > 0 else {
            return 1.0 / 1_000_000_000.0
        }
        return (Double(info.numer) / Double(info.denom)) / 1_000_000_000.0
    }()

    public init() {}

    public var nowWallClock: Date { Date() }

    /// Continuous monotonic clock that keeps advancing while the device sleeps (unlike `systemUptime`).
    public var monotonicUptimeSeconds: TimeInterval {
        Double(mach_continuous_time()) * Self.timebaseSecondsPerTick
    }

    public var bootSessionId: String { Self.osBootSessionId }
}
