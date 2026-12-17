import Foundation

/// Exact integer-tenth math matching iOS & Phase 2 Android Room/Kotlin parity.
/// All TURN points are stored and compared as exact integer tenths (`4.5 pts == 45`).
public enum QueueMath {
    /// Base Formula: `base_tenths = (price_cents + 50) // 100` (half-up price / 10).
    /// Examples: `$45.00 (4500c) -> 45 (4.5 pts)`, `$45.50 (4550c) -> 46 (4.6 pts)`.
    public static func baseTenths(priceCents: Int) -> Int {
        guard priceCents > 0 else { return 0 }
        return (priceCents + 50) / 100
    }

    /// Appointment Point Reduction Formula:
    /// `final_tenths = (base_tenths * (100 - reduction_pct) + 50) // 100`
    /// Applies strictly when `isAppointment == true` and `reductionPct > 0`.
    public static func finalTenths(
        baseTenths: Int,
        reductionPct: Int,
        isAppointment: Bool
    ) -> Int {
        guard baseTenths > 0 else { return 0 }
        guard isAppointment, reductionPct > 0 else { return baseTenths }
        let clampedPct = min(max(reductionPct, 0), 100)
        return (baseTenths * (100 - clampedPct) + 50) / 100
    }

    /// Formats integer tenths into a 1-decimal string (e.g., `45 -> "4.5"`, `0 -> "0.0"`).
    public static func formatTenths(_ tenths: Int) -> String {
        let sign = tenths < 0 ? "-" : ""
        let absVal = abs(tenths)
        return "\(sign)\(absVal / 10).\(absVal % 10)"
    }
}
