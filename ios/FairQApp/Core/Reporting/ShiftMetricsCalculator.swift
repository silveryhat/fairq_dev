import Foundation

public struct TechShiftTotal: Identifiable, Equatable, Sendable {
    public var id: String { techId }
    public let techId: String
    public let displayName: String
    public let turnCount: Int
    public let totalTenths: Int
}

public struct ShiftMetricsSummary: Equatable, Sendable {
    public let shiftSessionId: String
    public let shiftDate: String
    public let isInProgress: Bool
    public let servedClientsCount: Int
    public let totalRevenueCents: Int
    public let totalTenths: Int
    public let techTotals: [TechShiftTotal]
}

/// Canonical Shift Metrics Calculation Rule (Section 5D Tab 4), shared by on-screen summaries,
/// Owner Dashboard, Technician Portal My Records, and PDF Export:
/// - Keyed strictly by distinct `shift_session_id`.
/// - Served clients = distinct `root_client_group_id`s with >= 1 Finished or Auto-Closed service.
/// - Per-tech TURN pts & turn count = non-voided finished/auto-closed services (plus active/queued when mid-shift)
///   where that technician holds `> 0` credited pts in `splitLedger`.
/// - Salon revenue = non-voided finished/auto-closed services (plus active/queued when mid-shift)
///   counting `priceCents` ONCE across split transfers.
public enum ShiftMetricsCalculator {
    public static func calculate(
        shiftSessionId: String,
        shiftDate: String,
        isInProgress: Bool,
        services: [QueueServiceItem],
        techNamesById: [String: String]
    ) -> ShiftMetricsSummary {
        let sessionServices = services.filter { $0.shiftSessionId == shiftSessionId }

        let servedRoots = Set(
            sessionServices
                .filter { $0.status == .finished || $0.status == .autoClosed }
                .map(\.rootClientGroupId)
        )

        let countableStatuses: Set<AssignmentStatus> = isInProgress
            ? [.finished, .autoClosed, .active, .queued]
            : [.finished, .autoClosed]

        let countableServices = sessionServices.filter { countableStatuses.contains($0.status) }

        var totalRevenueCents = 0
        var totalTenths = 0
        var techAccum: [String: (turns: Int, tenths: Int)] = [:]

        for svc in countableServices {
            // Dollar price counted ONCE per service regardless of how many techs split pts
            totalRevenueCents += svc.priceCents
            for entry in svc.splitLedger where entry.creditedTenths > 0 {
                totalTenths += entry.creditedTenths
                var curr = techAccum[entry.techId] ?? (0, 0)
                curr.turns += 1
                curr.tenths += entry.creditedTenths
                techAccum[entry.techId] = curr
            }
        }

        let techTotals = techAccum.map { techId, stats in
            TechShiftTotal(
                techId: techId,
                displayName: techNamesById[techId] ?? techId,
                turnCount: stats.turns,
                totalTenths: stats.tenths
            )
        }.sorted { lhs, rhs in
            if lhs.totalTenths != rhs.totalTenths { return lhs.totalTenths > rhs.totalTenths }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }

        return ShiftMetricsSummary(
            shiftSessionId: shiftSessionId,
            shiftDate: shiftDate,
            isInProgress: isInProgress,
            servedClientsCount: servedRoots.count,
            totalRevenueCents: totalRevenueCents,
            totalTenths: totalTenths,
            techTotals: techTotals
        )
    }
}
