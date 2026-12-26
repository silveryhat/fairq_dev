import CoreGraphics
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

        // Add 5 techs (Free cap = 5) with deterministic presets tech_f_01..05
        let t1 = hub.addTechnician(displayName: "Tech 1", pin4: "1111")
        let t2 = hub.addTechnician(displayName: "Tech 2", pin4: "2222")
        let t3 = hub.addTechnician(displayName: "Tech 3", pin4: "3333")
        let t4 = hub.addTechnician(displayName: "Tech 4", pin4: "4444")
        let t5 = hub.addTechnician(displayName: "Tech 5", pin4: "5555")
        XCTAssertEqual(t1?.presetId, "tech_f_01")
        XCTAssertEqual(t2?.presetId, "tech_f_02")
        XCTAssertEqual(t3?.presetId, "tech_f_03")
        XCTAssertEqual(t4?.presetId, "tech_f_04")
        XCTAssertEqual(t5?.presetId, "tech_f_05")

        // 6th tech blocked by Free quota (5)
        XCTAssertNil(hub.addTechnician(displayName: "Tech 6", pin4: "6666"))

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

    func testAddTechnicianHonorsExplicitPresetAndRejectsGenderMismatch() {
        let liveQueue = LiveQueueViewModel(shiftState: ShiftState(), furnitureStore: nil, characterCache: nil)
        liveQueue.bellChimeEnabled = false
        let hub = OwnerHubViewModel(
            liveQueue: liveQueue,
            entitlementState: SalonEntitlementState(currentTier: .free)
        )

        let chosenMale = hub.addTechnician(displayName: "Minh", pin4: "4321", gender: .male, presetId: "tech_m_05")
        XCTAssertEqual(chosenMale?.presetId, "tech_m_05")

        let mismatched = hub.addTechnician(displayName: "Linh", pin4: "1234", gender: .female, presetId: "tech_m_02")
        XCTAssertNil(mismatched)
        XCTAssertNotNil(hub.lastErrorMessage)
    }

    func testUniformTintProcessorTintsClothingOnlyAndPreservesSkinAndFace() throws {
        UniformTintProcessor.clearCache()
        let width = 20
        let height = 100
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)

        func setPixel(x: Int, y: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
            let i = y * bytesPerRow + x * 4
            pixels[i] = r
            pixels[i + 1] = g
            pixels[i + 2] = b
            pixels[i + 3] = a
        }

        // Fill character bounding box y = 0..<100
        for y in 0..<height {
            for x in 4..<16 {
                if y < 30 {
                    // Head/face region (warm skin tone)
                    setPixel(x: x, y: y, r: 235, g: 190, b: 155)
                } else if y >= 45 && y <= 75 {
                    if x >= 12 {
                        // Hand/forearm skin inside clothing band
                        setPixel(x: x, y: y, r: 230, g: 185, b: 150)
                    } else if x == 4 {
                        // Dark #4A3528 outline pixel
                        setPixel(x: x, y: y, r: 45, g: 32, b: 24)
                    } else {
                        // Neutral light-gray scrub clothing
                        setPixel(x: x, y: y, r: 210, g: 215, b: 220)
                    }
                } else {
                    // Non-transparent silhouette filler
                    setPixel(x: x, y: y, r: 180, g: 180, b: 180)
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let sourceCtx = try XCTUnwrap(CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ))
        let sourceImg = try XCTUnwrap(sourceCtx.makeImage())

        // Apply bright blue uniform tint (#2060E0)
        let tintedImg = try XCTUnwrap(
            UniformTintProcessor.tintedClothingImage(from: sourceImg, uniformHex: "#2060E0", cacheKey: "test_blue")
        )

        var outPixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let outCtx = try XCTUnwrap(CGContext(
            data: &outPixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ))
        outCtx.draw(tintedImg, in: CGRect(x: 0, y: 0, width: width, height: height))

        func rgbAt(x: Int, y: Int) -> (r: Int, g: Int, b: Int) {
            let i = y * bytesPerRow + x * 4
            return (Int(outPixels[i]), Int(outPixels[i + 1]), Int(outPixels[i + 2]))
        }

        // 1. Face pixel (y = 15, x = 8) stays untouched
        let face = rgbAt(x: 8, y: 15)
        XCTAssertEqual(face.r, 235)
        XCTAssertEqual(face.g, 190)
        XCTAssertEqual(face.b, 155)

        // 2. Hand skin pixel inside clothing band (y = 60, x = 13) stays untouched
        let hand = rgbAt(x: 13, y: 60)
        XCTAssertEqual(hand.r, 230)
        XCTAssertEqual(hand.g, 185)
        XCTAssertEqual(hand.b, 150)

        // 3. Dark outline pixel (y = 60, x = 4) stays untouched
        let outline = rgbAt(x: 4, y: 60)
        XCTAssertEqual(outline.r, 45)
        XCTAssertEqual(outline.g, 32)
        XCTAssertEqual(outline.b, 24)

        // 4. Clothing pixel (y = 60, x = 8) shifts strongly to blue (B >> R)
        let cloth = rgbAt(x: 8, y: 60)
        XCTAssertGreaterThan(cloth.b, cloth.r + 100)
        XCTAssertGreaterThan(cloth.b, 170)
    }

    func testUniformTintProcessorTintsLowerPantCuffsWhilePreservingNeutralShoes() throws {
        UniformTintProcessor.clearCache()
        let width = 20
        let height = 100
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)

        func setPixel(x: Int, y: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
            let i = y * bytesPerRow + x * 4
            pixels[i] = r
            pixels[i + 1] = g
            pixels[i + 2] = b
            pixels[i + 3] = a
        }

        // Colored scrub top + pant legs down to y = 92, with raised back shoe at y = 84..89 on the right
        for y in 0..<height {
            for x in 4..<16 {
                if y < 35 {
                    setPixel(x: x, y: y, r: 235, g: 190, b: 155) // head/skin
                } else if y <= 92 {
                    if y >= 84 && x >= 11 {
                        // Raised neutral gray sneaker
                        setPixel(x: x, y: y, r: 185, g: 185, b: 186)
                    } else {
                        // Slate-blue scrubs (same as tech_f_03)
                        setPixel(x: x, y: y, r: 120, g: 143, b: 169)
                    }
                } else {
                    // Front neutral gray sneaker
                    setPixel(x: x, y: y, r: 185, g: 185, b: 186)
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let sourceCtx = try XCTUnwrap(CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ))
        let sourceImg = try XCTUnwrap(sourceCtx.makeImage())

        // Apply bright yellow uniform tint (#F2E618)
        let tintedImg = try XCTUnwrap(
            UniformTintProcessor.tintedClothingImage(from: sourceImg, uniformHex: "#F2E618", cacheKey: "test_yellow_legs")
        )

        var outPixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let outCtx = try XCTUnwrap(CGContext(
            data: &outPixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ))
        outCtx.draw(tintedImg, in: CGRect(x: 0, y: 0, width: width, height: height))

        func rgbAt(x: Int, y: Int) -> (r: Int, g: Int, b: Int) {
            let i = y * bytesPerRow + x * 4
            return (Int(outPixels[i]), Int(outPixels[i + 1]), Int(outPixels[i + 2]))
        }

        // Lower front pant cuff at y = 90 (below old 86% cutoff) is tinted yellow (R, G >> B)
        let lowerPant = rgbAt(x: 7, y: 90)
        XCTAssertGreaterThan(lowerPant.r, lowerPant.b + 80)
        XCTAssertGreaterThan(lowerPant.g, lowerPant.b + 80)

        // Raised back sneaker at y = 86 stays neutral gray
        let raisedShoe = rgbAt(x: 13, y: 86)
        XCTAssertLessThan(abs(raisedShoe.r - raisedShoe.b), 12)
        XCTAssertEqual(raisedShoe.r, 185)
    }

    func testUniformTintProcessorTintsShouldersAndPreservesOverlappingHair() throws {
        UniformTintProcessor.clearCache()
        let width = 20
        let height = 100
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)

        func setPixel(x: Int, y: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
            let i = y * bytesPerRow + x * 4
            pixels[i] = r
            pixels[i + 1] = g
            pixels[i + 2] = b
            pixels[i + 3] = a
        }

        // Lavender scrubs (tech_f_05) with shoulder collar at y = 34..36 and brown hair at x = 4..6, y = 30..42
        for y in 0..<height {
            for x in 4..<16 {
                if y < 34 {
                    setPixel(x: x, y: y, r: 235, g: 190, b: 155)
                } else if y <= 88 {
                    if y <= 42 && x <= 6 {
                        // Dark brown long hair overlapping shoulder band
                        setPixel(x: x, y: y, r: 72, g: 51, b: 46)
                    } else {
                        // Lavender scrub collar/shoulders/torso
                        setPixel(x: x, y: y, r: 201, g: 176, b: 215)
                    }
                } else {
                    setPixel(x: x, y: y, r: 185, g: 185, b: 185)
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let sourceCtx = try XCTUnwrap(CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ))
        let sourceImg = try XCTUnwrap(sourceCtx.makeImage())

        let tintedImg = try XCTUnwrap(
            UniformTintProcessor.tintedClothingImage(from: sourceImg, uniformHex: "#F2E618", cacheKey: "test_yellow_shoulder")
        )

        var outPixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let outCtx = try XCTUnwrap(CGContext(
            data: &outPixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ))
        outCtx.draw(tintedImg, in: CGRect(x: 0, y: 0, width: width, height: height))

        func rgbAt(x: Int, y: Int) -> (r: Int, g: Int, b: Int) {
            let i = y * bytesPerRow + x * 4
            return (Int(outPixels[i]), Int(outPixels[i + 1]), Int(outPixels[i + 2]))
        }

        // Shoulder collar at y = 35 (above old 37% cutoff) is tinted yellow
        let shoulder = rgbAt(x: 11, y: 35)
        XCTAssertGreaterThan(shoulder.r, shoulder.b + 80)
        XCTAssertGreaterThan(shoulder.g, shoulder.b + 80)

        // Overlapping brown hair at y = 39 stays untouched brown
        let hair = rgbAt(x: 5, y: 39)
        XCTAssertEqual(hair.r, 72)
        XCTAssertEqual(hair.g, 51)
        XCTAssertEqual(hair.b, 46)
    }

    func testUniformSyncToLiveFloorMidnightResetDateAndMergedPortalTabs() {
        let initialShift = ShiftState(
            shiftSessionId: "shift-old",
            shiftDate: "2026-12-18",
            lastResetDate: "2026-12-18"
        )
        let liveQueue = LiveQueueViewModel(shiftState: initialShift, furnitureStore: nil, characterCache: nil)
        liveQueue.bellChimeEnabled = false
        let hub = OwnerHubViewModel(liveQueue: liveQueue)

        // 1. Uniform mode & hex color propagate immediately to LiveQueueViewModel for the 2.5D Salon Floor
        hub.uniformMode = .salonUniform
        hub.uniformColorHex = "#B8654B"
        XCTAssertEqual(liveQueue.uniformMode, .salonUniform)
        XCTAssertEqual(liveQueue.uniformColorHex, "#B8654B")

        // 2. Midnight reset event populates `{date}` parameter instead of leaving raw placeholder
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 19
        comps.hour = 9
        comps.timeZone = TimeZone(identifier: "UTC")
        let nextDayDate = Calendar(identifier: .gregorian).date(from: comps)!
        let didReset = liveQueue.runMidnightResetIfNeeded(
            clock: MockTestClock(wallClock: nextDayDate, monotonic: 100, bootSessionId: "test-boot"),
            timezoneIdentifier: "UTC"
        )
        XCTAssertTrue(didReset)
        let resetEvent = liveQueue.eventLog.first(where: { $0.event.type == .midnightReset })
        XCTAssertEqual(resetEvent?.event.parameters["date"], "2026-12-19")

        let loc = LocalizationManager(
            initialLanguage: .en,
            packs: [
                .en: ["event.midnight_reset": "Daily queue reset completed for {date}"],
                .vi: ["event.midnight_reset": "Đã đặt lại danh sách tua ngày {date}"]
            ]
        )
        if let payload = resetEvent?.event {
            let renderedEn = loc.renderEvent(payload)
            XCTAssertEqual(renderedEn, "Daily queue reset completed for 2026-12-19")
            XCTAssertFalse(renderedEn.contains("{date}"))
            loc.setLanguage(.vi)
            let renderedVi = loc.renderEvent(payload)
            XCTAssertEqual(renderedVi, "Đã đặt lại danh sách tua ngày 2026-12-19")
        }

        // 3. Technician Portal has merged Profile Editor + My Records tabs
        let portal = TechnicianPortalViewModel(liveQueue: liveQueue)
        XCTAssertEqual(portal.selectedTab, .profileEditor)
        XCTAssertEqual(TechnicianPortalTab.allCases, [.profileEditor, .records])
    }

    func testSelectedHistoryDateQueriesPastShiftFromSQLite() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FairQHistoryTests_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let db = try DatabaseManager(directoryURL: tempDir)
        let store = SalonDatabaseStore(databaseManager: db)
        let nowMs: Int64 = 1_750_000_000_000

        try db.dbQueue.write { conn in
            try SalonConfigRecord(
                id: 1, salonName: "Test Salon", salonAddress: nil, timezoneIdentifier: "UTC",
                appLanguage: "en", floorPresetMode: "live", uiTheme: "warm_spa", seasonalTheme: "none",
                uniformMode: "preset_colors", uniformColorHex: "#6F998E", lateRuleEnabled: false,
                lateRuleGraceMinutes: 30, ownerAuthMode: "pin6", ownerPinHash: nil,
                cloudBackupEnabled: false, cloudKeyMode: "passphrase", sourcePlatform: "ios",
                lastResetDate: "2026-12-20", cachedTier: "free", pendingDowngradeTier: nil,
                createdAtMs: nowMs, updatedAtMs: nowMs
            ).insert(conn)

            try TechnicianRecord(
                id: "t1", displayName: "Bebe", presetId: "tech_f_01", creationSeq: 0,
                pinHash: "hash", activeStatus: "active", isClockedIn: false, queueState: "idle",
                queueOrder: 0, isLateActive: false, latePermanentlyCleared: false,
                clockedInAtMs: nil, createdAtMs: nowMs, updatedAtMs: nowMs
            ).insert(conn)

            try ShiftSessionRecord(
                id: "shift-past", shiftDate: "2026-12-18", status: "auto_closed",
                openedAtMs: nowMs - 172_800_000, closedAtMs: nowMs - 86_400_000
            ).insert(conn)

            try ShiftSessionRecord(
                id: "shift-today", shiftDate: "2026-12-20", status: "open",
                openedAtMs: nowMs, closedAtMs: nil
            ).insert(conn)

            try ServiceAssignmentRecord(
                id: "svc-past", shiftSessionId: "shift-past", clientGroupId: "cg1", rootClientGroupId: "cg1",
                serviceId: nil, serviceNameSnapshot: "Gel Pedicure", priceCentsSnapshot: 5000,
                stationType: "pedicure", baseTenths: 50, reductionPct: 0, finalTenths: 50,
                status: "finished", isAppointment: false, assignedTechId: "t1", queueOrder: 0,
                serviceSequenceId: 1, assignedAtMs: nowMs - 170_000_000, finishedAtMs: nowMs - 169_000_000
            ).insert(conn)

            try SplitLedgerRecord(
                id: "split-past", assignmentId: "svc-past", techId: "t1",
                creditedTenths: 50, earnedWhileLate: false
            ).insert(conn)
        }

        let liveQueue = LiveQueueViewModel(furnitureStore: nil, characterCache: nil, persistenceStore: store)
        let hub = OwnerHubViewModel(liveQueue: liveQueue, persistenceStore: store)
        let snap = try XCTUnwrap(store.loadHydrationSnapshot())
        hub.hydrate(from: snap)
        hub.timezoneIdentifier = "UTC"

        XCTAssertTrue(hub.isViewingLiveShift)

        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 18
        comps.hour = 12
        comps.timeZone = TimeZone(identifier: "UTC")
        hub.selectedHistoryDate = Calendar(identifier: .gregorian).date(from: comps)!

        XCTAssertFalse(hub.isViewingLiveShift)
        let report = hub.selectedHistoryReport
        XCTAssertEqual(report.summary.shiftDate, "2026-12-18")
        XCTAssertEqual(report.summary.servedClientsCount, 1)
        XCTAssertEqual(report.summary.totalRevenueCents, 5000)
        XCTAssertEqual(report.summary.totalTenths, 50)
        XCTAssertEqual(report.summary.techTotals.first?.displayName, "Bebe")
    }

    func testPDFSanitizedFileNameAddressAndTempCleanup() throws {
        let safe = BundledFontPDFExporter.sanitizedFileName("A/B Spa & ../Nail_2026-12-26")
        XCTAssertFalse(safe.contains("/"))
        XCTAssertFalse(safe.contains(".."))
        XCTAssertTrue(safe.hasSuffix(".pdf"))

        let summary = ShiftMetricsSummary(
            shiftSessionId: "shift-1",
            shiftDate: "2026-12-26",
            isInProgress: false,
            servedClientsCount: 1,
            totalRevenueCents: 4000,
            totalTenths: 40,
            techTotals: []
        )
        let pdfData = try BundledFontPDFExporter.renderShiftReportPDF(
            summary: summary,
            renderedEvents: [],
            options: ShiftPDFExportOptions(
                salonName: "A/B Spa",
                salonAddress: "123 Blossom Ave, Suite 4",
                language: .en,
                omitDollarValues: false
            ),
            bundle: Bundle(for: OwnerHubAndPDFTests.self)
        )
        let doc = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertTrue((doc.string ?? "").contains("123 Blossom Ave"))

        let url = try BundledFontPDFExporter.writeTemporaryPDF(data: pdfData, fileName: "A/B Spa_2026-12-26.pdf")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        BundledFontPDFExporter.cleanupTemporaryPDFs()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testUniformTintProcessorHexScopedCachePreventsCollision() throws {
        UniformTintProcessor.clearCache()
        let width = 16
        let height = 80
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        for y in 0..<height {
            for x in 4..<12 {
                let i = y * bytesPerRow + x * 4
                pixels[i] = 200; pixels[i + 1] = 205; pixels[i + 2] = 210; pixels[i + 3] = 255
            }
        }
        let cs = CGColorSpaceCreateDeviceRGB()
        let bi = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let ctx = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: cs, bitmapInfo: bi))
        let img = try XCTUnwrap(ctx.makeImage())

        let redImg = try XCTUnwrap(UniformTintProcessor.tintedClothingImage(from: img, uniformHex: "#E02020", cacheKey: "shared_slot"))
        let blueImg = try XCTUnwrap(UniformTintProcessor.tintedClothingImage(from: img, uniformHex: "#2040E0", cacheKey: "shared_slot"))

        var out = [UInt8](repeating: 0, count: bytesPerRow * height)
        let outCtx = try XCTUnwrap(CGContext(data: &out, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: cs, bitmapInfo: bi))
        outCtx.draw(blueImg, in: CGRect(x: 0, y: 0, width: width, height: height))
        let mid = 45 * bytesPerRow + 8 * 4
        XCTAssertNotEqual(redImg, blueImg)
        XCTAssertGreaterThan(Int(out[mid + 2]), Int(out[mid]) + 80)
    }
}
