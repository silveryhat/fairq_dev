import PDFKit
import XCTest
@testable import FairQApp

@MainActor
final class OwnerHubAndPDFTests: XCTestCase {
    func testBundledNotoSansFontLoadsAndIsNotSystemFont() throws {
        let font = try BundledFontPDFExporter.loadBundledFont(size: 14, bundle: Bundle(for: OwnerHubAndPDFTests.self))
        XCTAssertTrue(font.fontName.lowercased().contains("noto"), "Expected bundled NotoSans font, got \(font.fontName)")
        XCTAssertFalse(font.fontName.hasPrefix(".SFUI"), "Must never use iOS SF Pro systemFont")
    }

    func testVietnameseAndEnglishPDFExportWithOmitDollarValues() throws {
        let summary = ShiftMetricsSummary(
            shiftSessionId: "shift-2026-12-16",
            shiftDate: "2026-12-16",
            isInProgress: false,
            servedClientsCount: 3,
            totalRevenueCents: 12_500,
            totalTenths: 125,
            techTotals: [
                TechShiftTotal(techId: "t1", displayName: "Linh Nguy\u{1EC5}n", turnCount: 2, totalTenths: 80),
                TechShiftTotal(techId: "t2", displayName: "Minh Tr\u{1EA7}n", turnCount: 1, totalTenths: 45)
            ]
        )
        let bundle = Bundle(for: OwnerHubAndPDFTests.self)

        // 1. Vietnamese PDF WITH dollar values
        let viData = try BundledFontPDFExporter.renderShiftReportPDF(
            summary: summary,
            renderedEvents: ["Linh Nguy\u{1EC5}n \u{0111}\u{00E3} ho\u{00E0}n th\u{00E0}nh Gel ($45.00, +4.5 pts)"],
            options: ShiftPDFExportOptions(salonName: "Ti\u{1EC7}m Nail & Spa", language: .vi, omitDollarValues: false),
            bundle: bundle
        )
        XCTAssertEqual(String(decoding: viData.prefix(5), as: UTF8.self), "%PDF-")
        let viDoc = try XCTUnwrap(PDFDocument(data: viData))
        XCTAssertGreaterThanOrEqual(viDoc.pageCount, 1)
        let viText = viDoc.string ?? ""
        XCTAssertTrue(viText.contains("$125.00"))
        XCTAssertTrue(viText.contains("Linh Nguy\u{1EC5}n"))

        // 2. English PDF with Omit Dollar Values = true -> hides $125.00 while keeping pts
        let enOmitData = try BundledFontPDFExporter.renderShiftReportPDF(
            summary: summary,
            renderedEvents: ["Linh Nguy\u{1EC5}n completed Gel (+4.5 pts)"],
            options: ShiftPDFExportOptions(salonName: "Royal Nail & Spa", language: .en, omitDollarValues: true),
            bundle: bundle
        )
        let enDoc = try XCTUnwrap(PDFDocument(data: enOmitData))
        let enText = enDoc.string ?? ""
        XCTAssertFalse(enText.contains("$125.00"))
        XCTAssertTrue(enText.contains("12.5 pts"))
    }

    func testShiftMetricsCountsSplitRevenueOnceAndDistinctRootClients() throws {
        var state = ShiftState(shiftSessionId: "shift-1", shiftDate: "2026-12-16")
        state.technicians["t1"] = QueuedTechnician(id: "t1", displayName: "Bebe", presetId: "tech_f_01")
        state.technicians["t2"] = QueuedTechnician(id: "t2", displayName: "Johnny", presetId: "tech_m_01")

        try FairTurnQueueEngine.clockIn(techId: "t1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "t2", dayOfWeek: 3, localMinutesSinceMidnight: 541, nowMs: 1100, state: &state)

        // Same client gets 2 services ($50 + $50 = $100), s2 is split-transferred 2.0 / 3.0 pts
        try FairTurnQueueEngine.assignServices(
            to: "t1",
            items: [
                AssignServiceInput(id: "s1", serviceName: "Mani", priceCents: 5000),
                AssignServiceInput(id: "s2", serviceName: "Pedi", priceCents: 5000)
            ],
            sameClient: true,
            nowMs: 2000,
            state: &state
        )
        try FairTurnQueueEngine.transferServices(
            serviceIds: ["s2"],
            from: "t1",
            to: "t2",
            keptTenthsByServiceId: ["s2": 20],
            state: &state
        )
        try FairTurnQueueEngine.finishActiveService(for: "t1", nowMs: 3000, state: &state)
        try FairTurnQueueEngine.finishActiveService(for: "t2", nowMs: 3100, state: &state)

        let metrics = ShiftMetricsCalculator.calculate(
            shiftSessionId: "shift-1",
            shiftDate: "2026-12-16",
            isInProgress: false,
            services: Array(state.services.values),
            techNamesById: ["t1": "Bebe", "t2": "Johnny"]
        )

        // Served clients = 1 distinct root_client_group_id; revenue = $100 (NOT $150!)
        XCTAssertEqual(metrics.servedClientsCount, 1)
        XCTAssertEqual(metrics.totalRevenueCents, 10_000)
        XCTAssertEqual(metrics.totalTenths, 100)
        XCTAssertEqual(metrics.techTotals.first(where: { $0.techId == "t1" })?.totalTenths, 70)
        XCTAssertEqual(metrics.techTotals.first(where: { $0.techId == "t2" })?.totalTenths, 30)
    }

    func testOwnerHubTab2DeterministicPresetQuotaAndSoftDeleteGuard() {
        let liveQueue = LiveQueueViewModel(shiftState: ShiftState(), furnitureStore: nil, characterCache: nil)
        liveQueue.bellChimeEnabled = false
        let hub = OwnerHubViewModel(
            liveQueue: liveQueue,
            entitlementState: SalonEntitlementState(currentTier: .free)
        )

        // Add 4 techs (Free cap = 4) with deterministic presets tech_f_01..04
        let t1 = hub.addTechnician(displayName: "Tech 1", pin4: "1111")
        let t2 = hub.addTechnician(displayName: "Tech 2", pin4: "2222")
        let t3 = hub.addTechnician(displayName: "Tech 3", pin4: "3333")
        let t4 = hub.addTechnician(displayName: "Tech 4", pin4: "4444")
        XCTAssertEqual(t1?.presetId, "tech_f_01")
        XCTAssertEqual(t2?.presetId, "tech_f_02")
        XCTAssertEqual(t3?.presetId, "tech_f_03")
        XCTAssertEqual(t4?.presetId, "tech_f_04")

        // 5th tech blocked by Free quota (4)
        XCTAssertNil(hub.addTechnician(displayName: "Tech 5", pin4: "5555"))

        // Soft-delete blocked while tech has an active service
        liveQueue.clockIn(techId: t1!.id)
        liveQueue.assign(to: t1!.id, items: [AssignServiceInput(serviceName: "Gel", priceCents: 4000)], sameClient: true)
        XCTAssertFalse(hub.softDeleteTechnician(techId: t1!.id))

        // After finishing service, soft-delete succeeds
        liveQueue.finishActiveService(for: t1!.id)
        XCTAssertTrue(hub.softDeleteTechnician(techId: t1!.id))
    }

    func testSalonSettingsDefaultsGenderAddEditTechAndEditDeleteServices() {
        let liveQueue = LiveQueueViewModel(shiftState: ShiftState(), furnitureStore: nil, characterCache: nil)
        liveQueue.bellChimeEnabled = false
        let hub = OwnerHubViewModel(
            liveQueue: liveQueue,
            entitlementState: SalonEntitlementState(currentTier: .free)
        )

        // Default tab is Salon
        XCTAssertEqual(hub.selectedTab, .salonInfo)

        // Gender-aware technician creation
        let maleTech = hub.addTechnician(displayName: "Kevin", pin4: "1234", gender: .male)
        XCTAssertEqual(maleTech?.presetId, "tech_m_01")
        let femaleTech = hub.addTechnician(displayName: "Bebe", pin4: "5678", gender: .female)
        XCTAssertEqual(femaleTech?.presetId, "tech_f_01")

        // Edit technician name, avatar preset, and PIN
        XCTAssertTrue(hub.updateTechnician(techId: maleTech!.id, displayName: "Kevin Tran", presetId: "tech_m_03", newPin4: "9876"))
        XCTAssertEqual(liveQueue.shiftState.technicians[maleTech!.id]?.displayName, "Kevin Tran")
        XCTAssertEqual(liveQueue.shiftState.technicians[maleTech!.id]?.presetId, "tech_m_03")

        // Edit preset service
        let preset = liveQueue.catalogServices.first!
        XCTAssertTrue(hub.updateService(id: preset.id, name: "Signature Manicure", priceCents: 3200, stationType: .nailDesk, categoryName: "Manicures"))
        let updated = liveQueue.catalogServices.first(where: { $0.id == preset.id })
        XCTAssertEqual(updated?.name, "Signature Manicure")
        XCTAssertEqual(updated?.priceCents, 3200)

        // Delete preset service
        let beforeDelete = liveQueue.catalogServices.count
        hub.deleteService(id: preset.id)
        XCTAssertEqual(liveQueue.catalogServices.count, beforeDelete - 1)
        XCTAssertNil(liveQueue.catalogServices.first(where: { $0.id == preset.id }))

        // Blank category rejected
        let second = liveQueue.catalogServices.first!
        XCTAssertFalse(hub.updateService(id: second.id, name: second.name, priceCents: second.priceCents, stationType: second.stationType, categoryName: "   "))
        XCTAssertNotNil(hub.lastErrorMessage)

        // Queue action error surfaces cleanly instead of failing silently
        liveQueue.clockIn(techId: "non-existent-id")
        XCTAssertNotNil(liveQueue.lastErrorMessage)
    }
}
