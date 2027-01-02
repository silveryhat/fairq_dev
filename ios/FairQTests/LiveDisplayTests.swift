import Foundation
import XCTest
@testable import FairQApp

@MainActor
final class LiveDisplayTests: XCTestCase {
    private func makeIsolatedDefaults() -> UserDefaults {
        let suite = "com.fairq.tests.livedisplay.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func testPaidPlanViewerCaps() {
        XCTAssertEqual(SubscriptionTier.free.liveDisplayViewerCap, 0)
        XCTAssertFalse(SubscriptionTier.free.supportsLiveDisplay)

        XCTAssertEqual(SubscriptionTier.standard.liveDisplayViewerCap, 2)
        XCTAssertTrue(SubscriptionTier.standard.supportsLiveDisplay)

        XCTAssertEqual(SubscriptionTier.pro.liveDisplayViewerCap, 5)
        XCTAssertTrue(SubscriptionTier.pro.supportsLiveDisplay)
    }

    func testViewerRegistryEnforcesStandard2AndPro5CapsWithCleanRefresh() {
        let registry = LiveDisplayViewerRegistry(maxViewers: 2, sessionToken: "ABC23456")

        // Unauthorized token rejected
        XCTAssertEqual(
            registry.acquireSlot(token: "WRONG", deviceId: "dev-1", connectionId: UUID()),
            .unauthorized
        )

        // Device 1 & 2 succeed on Standard (cap = 2)
        let conn1 = UUID()
        let conn2 = UUID()
        XCTAssertEqual(
            registry.acquireSlot(token: "ABC23456", deviceId: "dev-1", connectionId: conn1),
            .granted(replacedConnectionId: nil)
        )
        XCTAssertEqual(
            registry.acquireSlot(token: "ABC23456", deviceId: "dev-2", connectionId: conn2),
            .granted(replacedConnectionId: nil)
        )
        XCTAssertEqual(registry.activeViewerCount, 2)

        // Same device refreshing replaces its own slot without hitting the limit
        let conn1Refresh = UUID()
        XCTAssertEqual(
            registry.acquireSlot(token: "ABC23456", deviceId: "dev-1", connectionId: conn1Refresh),
            .granted(replacedConnectionId: conn1)
        )
        XCTAssertEqual(registry.activeViewerCount, 2)

        // 3rd distinct device is blocked cleanly
        XCTAssertEqual(
            registry.acquireSlot(token: "ABC23456", deviceId: "dev-3", connectionId: UUID()),
            .limitReached(active: 2, limit: 2)
        )

        // Upgrade to Pro (cap = 5) allows 3 more distinct devices (total 5), blocks 6th
        XCTAssertTrue(registry.updateLimit(5).isEmpty)
        for i in 3...5 {
            XCTAssertEqual(
                registry.acquireSlot(token: "ABC23456", deviceId: "dev-\(i)", connectionId: UUID()),
                .granted(replacedConnectionId: nil)
            )
        }
        XCTAssertEqual(registry.activeViewerCount, 5)
        XCTAssertEqual(
            registry.acquireSlot(token: "ABC23456", deviceId: "dev-6", connectionId: UUID()),
            .limitReached(active: 5, limit: 5)
        )

        // Downgrade Pro (5) -> Standard (2) immediately returns 3 excess connections
        let droppedOnStandard = registry.updateLimit(2)
        XCTAssertEqual(droppedOnStandard.count, 3)
        XCTAssertEqual(registry.activeViewerCount, 2)

        // Rotate token disconnects remaining 2 and invalidates old token
        let rotated = registry.rotateTokenAndDisconnectAll()
        XCTAssertEqual(rotated.disconnectedIds.count, 2)
        XCTAssertNotEqual(rotated.newToken, "ABC23456")
        XCTAssertEqual(registry.activeViewerCount, 0)
        XCTAssertFalse(registry.validateToken("ABC23456"))
        XCTAssertTrue(registry.validateToken(rotated.newToken))
    }

    func testPrivacyAbbreviationAndSnapshotStripsPointsAndPrices() throws {
        XCTAssertEqual(LiveDisplayPrivacy.abbreviateClientName("Sarah Miller"), "Sarah M.")
        XCTAssertEqual(LiveDisplayPrivacy.abbreviateClientName("  Minh   Nguyen  "), "Minh N.")
        XCTAssertEqual(LiveDisplayPrivacy.abbreviateClientName("Chloe"), "Chloe")
        XCTAssertEqual(LiveDisplayPrivacy.abbreviateClientName("   "), "")

        var shift = ShiftState(
            shiftSessionId: "shift-live-1",
            shiftDate: "2026-12-18",
            lastResetDate: "2026-12-18",
            lastUnlockedDate: "2026-12-18"
        )
        shift.technicians["t1"] = QueuedTechnician(
            id: "t1", displayName: "Bebe", presetId: "tech_f_03",
            isClockedIn: true, queueState: .idle, turnPointsTenths: 35, clockInTimeMs: 1000, sequenceId: 1
        )
        shift.technicians["t2"] = QueuedTechnician(
            id: "t2", displayName: "Tina", presetId: "tech_f_04",
            isClockedIn: true, queueState: .busy, turnPointsTenths: 75, clockInTimeMs: 1100, sequenceId: 2
        )
        let svc = QueueServiceItem(
            id: "s1", shiftSessionId: "shift-live-1", assignedTechId: "t2",
            clientGroupId: "cg1", rootClientGroupId: "cg1", serviceName: "Deluxe Pedicure",
            priceCents: 6500, stationType: .pedicure, baseTenths: 65, reductionPct: 0, finalTenths: 65,
            isAppointment: false, status: .active, queueOrder: 0, createdAtMs: 1200, serviceSequenceId: 1,
            splitLedger: [SplitLedgerEntry(techId: "t2", creditedTenths: 65)]
        )
        shift.services[svc.id] = svc

        let loc = LocalizationManager(initialLanguage: .en, bundle: Bundle(for: LiveDisplayTests.self))
        let snapshot = LiveDisplayPrivacy.buildSnapshot(
            salonName: "Royal Nail & Spa",
            shiftState: shift,
            stationMap: StationAssignmentMap(seatsByTechId: ["t2": .pedicureChair(index: 0)]),
            renderMode: .live,
            seasonalTheme: .none,
            floorTileStyle: .travertineSand,
            wallSlatStyle: .sageGreen,
            ongDiaAltarStyle: .honeyOak,
            waterFountainStyle: .zenBamboo,
            tapReactionByTechId: [:],
            displayMode: .floorAndRoster,
            interfaceTheme: .warmSpa,
            localization: loc
        )

        XCTAssertFalse(snapshot.isLocked)
        XCTAssertEqual(snapshot.idleTechs.count, 1)
        XCTAssertTrue(snapshot.idleTechs[0].isUpNext)
        XCTAssertEqual(snapshot.idleTechs[0].rank, 1)
        XCTAssertEqual(snapshot.busyTechs.count, 1)
        XCTAssertEqual(snapshot.busyTechs[0].serviceName, "Deluxe Pedicure")
        XCTAssertNotNil(snapshot.floor)
        XCTAssertEqual(snapshot.floor?.tileStyle, "travertine_sand")

        // Verify JSON never leaks turnPointsTenths or priceCents
        let encoded = try JSONEncoder().encode(snapshot)
        let jsonString = String(decoding: encoded, as: UTF8.self)
        XCTAssertFalse(jsonString.contains("turnPoints"))
        XCTAssertFalse(jsonString.contains("priceCents"))
        XCTAssertFalse(jsonString.contains("6500"))

        // Roster-only mode omits floor payload
        let rosterOnly = LiveDisplayPrivacy.buildSnapshot(
            salonName: "Royal Nail & Spa",
            shiftState: shift,
            stationMap: StationAssignmentMap(),
            renderMode: .live,
            seasonalTheme: .none,
            floorTileStyle: .oakPlank,
            wallSlatStyle: .warmOak,
            ongDiaAltarStyle: .none,
            waterFountainStyle: .none,
            tapReactionByTechId: [:],
            displayMode: .rosterOnly,
            interfaceTheme: .warmSpa,
            localization: loc
        )
        XCTAssertNil(rosterOnly.floor)

        // Daily Lock hides all active roster/client/floor details
        var lockedShift = shift
        lockedShift.lastUnlockedDate = nil
        let lockedSnap = LiveDisplayPrivacy.buildSnapshot(
            salonName: "Royal Nail & Spa",
            shiftState: lockedShift,
            stationMap: StationAssignmentMap(),
            renderMode: .live,
            seasonalTheme: .none,
            floorTileStyle: .oakPlank,
            wallSlatStyle: .warmOak,
            ongDiaAltarStyle: .none,
            waterFountainStyle: .none,
            tapReactionByTechId: [:],
            displayMode: .floorAndRoster,
            interfaceTheme: .warmSpa,
            localization: loc
        )
        XCTAssertTrue(lockedSnap.isLocked)
        XCTAssertTrue(lockedSnap.idleTechs.isEmpty)
        XCTAssertTrue(lockedSnap.busyTechs.isEmpty)
        XCTAssertTrue(lockedSnap.waitingClients.isEmpty)
        XCTAssertNil(lockedSnap.floor)
    }

    func testHTTPRequestParsingAndPathTraversalProtection() throws {
        let raw = Data("GET /events?k=XYZ789&d=phone-1 HTTP/1.1\r\nHost: 192.168.1.20:8484\r\n\r\n".utf8)
        let parsed = try XCTUnwrap(LiveDisplayHTTPRequest.parse(raw))
        XCTAssertEqual(parsed.method, "GET")
        XCTAssertEqual(parsed.path, "/events")
        XCTAssertEqual(parsed.queryItems["k"], "XYZ789")
        XCTAssertEqual(parsed.queryItems["d"], "phone-1")

        // Create a temporary sandboxed Assets root to verify traversal blocking
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("fairq_assets_\(UUID().uuidString)")
        let furnDir = tempRoot.appendingPathComponent("furniture")
        try FileManager.default.createDirectory(at: furnDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let validFile = furnDir.appendingPathComponent("furniture_manifest.json")
        try Data("{}".utf8).write(to: validFile)
        let secretFile = tempRoot.appendingPathComponent("secret.txt")
        try Data("secret".utf8).write(to: secretFile)

        XCTAssertNotNil(LiveDisplayHTTPServer.safeAssetURL(relativePath: "furniture/furniture_manifest.json", assetsRootURL: tempRoot))
        XCTAssertNil(LiveDisplayHTTPServer.safeAssetURL(relativePath: "../secret.txt", assetsRootURL: tempRoot))
        XCTAssertNil(LiveDisplayHTTPServer.safeAssetURL(relativePath: "furniture/../../etc/passwd", assetsRootURL: tempRoot))
        XCTAssertNil(LiveDisplayHTTPServer.safeAssetURL(relativePath: "secret.txt", assetsRootURL: tempRoot))
        XCTAssertNil(LiveDisplayHTTPServer.safeAssetURL(relativePath: "/etc/passwd", assetsRootURL: tempRoot))
    }

    func testManagerGatingPaidTierAndNetworkTransitions() {
        let defaults = makeIsolatedDefaults()
        let liveQueue = LiveQueueViewModel()
        let ownerHub = OwnerHubViewModel(
            liveQueue: liveQueue,
            entitlementState: SalonEntitlementState(currentTier: .free)
        )
        let loc = LocalizationManager(initialLanguage: .en, bundle: Bundle(for: LiveDisplayTests.self))

        var fakeIP: String? = "192.168.1.55"
        let manager = LiveDisplayManager(
            liveQueue: liveQueue,
            ownerHub: ownerHub,
            localization: loc,
            defaults: defaults,
            enableSystemSideEffects: false,
            qaBypassEnabled: false,
            ipAddressProvider: { fakeIP }
        )
        manager.isLiveQueueRouteActive = true

        // 1. Free tier blocks enabling & hides bottom-bar button
        XCTAssertFalse(manager.isFeatureUnlocked)
        XCTAssertFalse(manager.shouldShowBottomBarButton)
        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertEqual(manager.status, .disabled)

        // 2. Upgrade to Standard ($8): allows enabling immediately without a checkbox
        ownerHub.entitlementState.currentTier = .standard
        manager.handleTierChange(to: .standard)
        XCTAssertEqual(manager.viewerLimit, 2)
        XCTAssertTrue(manager.canUpgradeToProForMoreViewers)

        XCTAssertTrue(manager.setEnabled(true))
        XCTAssertTrue(manager.shouldShowBottomBarButton)
        XCTAssertTrue(manager.status.isRunning)
        XCTAssertNotNil(manager.displayURL)
        XCTAssertNotNil(manager.makeQRCodeImage())

        // 3. No Wi-Fi -> transitions cleanly to waitingForWifi
        fakeIP = nil
        manager.refreshNetworkAndStatus()
        XCTAssertEqual(manager.status, .waitingForWifi)
        XCTAssertNil(manager.displayURL)

        // 4. Wi-Fi restored -> running again
        fakeIP = "192.168.1.55"
        manager.refreshNetworkAndStatus()
        XCTAssertTrue(manager.status.isRunning)

        // 5. Downgrade to Free -> immediately disables & hides bottom-bar button
        ownerHub.entitlementState.currentTier = .free
        manager.handleTierChange(to: .free)
        XCTAssertFalse(manager.isEnabled)
        XCTAssertFalse(manager.shouldShowBottomBarButton)
        XCTAssertEqual(manager.status, .disabled)
    }

    // TODO(PRE-RELEASE REMOVE): Delete this test when removing `LiveDisplayManager.qaUnlockBypassEnabled`.
    func testQABypassUnlocksFreeTierForPreReleaseTesting() {
        let defaults = makeIsolatedDefaults()
        let liveQueue = LiveQueueViewModel()
        let ownerHub = OwnerHubViewModel(
            liveQueue: liveQueue,
            entitlementState: SalonEntitlementState(currentTier: .free)
        )
        let loc = LocalizationManager(initialLanguage: .en, bundle: Bundle(for: LiveDisplayTests.self))

        let manager = LiveDisplayManager(
            liveQueue: liveQueue,
            ownerHub: ownerHub,
            localization: loc,
            defaults: defaults,
            enableSystemSideEffects: false,
            qaBypassEnabled: true,
            ipAddressProvider: { "192.168.1.55" }
        )
        manager.isLiveQueueRouteActive = true

        XCTAssertTrue(manager.isFeatureUnlocked)
        XCTAssertEqual(manager.viewerLimit, 5)
        XCTAssertTrue(manager.setEnabled(true))
        XCTAssertTrue(manager.shouldShowBottomBarButton)
        XCTAssertTrue(manager.status.isRunning)
    }

    func testHTMLTemplateSinglePassPreventsTokenInjectionAndEscapesScriptBreakout() {
        let secret = "SECRET88"
        let maliciousSalon = "Evil __JS_TOKEN__ __CSS_TOKEN__ </script><script>alert(1)</script>"
        let html = LiveDisplayHTMLTemplate.viewerHTML(
            token: secret,
            initialSalonName: maliciousSalon,
            language: "en"
        )
        // Title must retain literal escaped text and NEVER substitute secret token into <title>
        XCTAssertTrue(html.contains("<title>Evil __JS_TOKEN__ __CSS_TOKEN__ &lt;/script&gt;"))
        XCTAssertFalse(html.contains("<title>Evil SECRET88"))
        XCTAssertTrue(html.contains("const TOKEN = 'SECRET88';"))
        // Redundant /state race fetch removed
        XCTAssertFalse(html.contains("fetch('/state"))
    }

    func testViewerRegistryDeviceIdSanitizationAndOriginFormRequestGuard() {
        let registry = LiveDisplayViewerRegistry(maxViewers: 2, sessionToken: "ABC23456")
        let conn = UUID()
        let noisyId = "  tv-lobby-1/../../bad  "
        XCTAssertEqual(
            registry.acquireSlot(token: "ABC23456", deviceId: noisyId, connectionId: conn),
            .granted(replacedConnectionId: nil)
        )
        XCTAssertTrue(registry.hasActiveSlot(deviceId: "tv-lobby-1bad"))
        XCTAssertFalse(registry.hasActiveSlot(deviceId: "unregistered-device"))

        // Non-origin-form HTTP request targets must be rejected
        let badRaw = Data("GET http://example.com/events?k=ABC23456 HTTP/1.1\r\nHost: localhost\r\n\r\n".utf8)
        XCTAssertNil(LiveDisplayHTTPRequest.parse(badRaw))
    }

    func testHTMLTemplateNativeFloorParityGuardrails() {
        let html = LiveDisplayHTMLTemplate.viewerHTML(
            token: "PARITY99",
            initialSalonName: "Nails by Bebe",
            language: "en"
        )

        // 1. Must never reintroduce duplicate fish tank overlay or legacy pedicure platform
        XCTAssertFalse(html.contains("fish_tank_glass_front"), "Aquarium must use single-tank interleave, never duplicate fish_tank_glass_front")
        XCTAssertFalse(html.contains("pedicure_platform_module"), "Pedicure chairs sit directly on floor with contact shadow")

        // 2. Shared walk playback FPS must match native SalonFloorLayout.walkPlaybackFPS
        XCTAssertTrue(html.contains("const WALK_PLAYBACK_FPS = \(SalonFloorLayout.walkPlaybackFPS);"))

        // 3. Resilient roaming on room resize, non-looping tap reactions, and reception desk salon name
        XCTAssertTrue(html.contains("lastLayoutKey"))
        XCTAssertTrue(html.contains("reactionStartByTechId"))
        XCTAssertTrue(html.contains("drawReceptionDeskSalonName"))
        XCTAssertTrue(html.contains("requestChar('fish', f, 'swim', 'NW')"))

        // 4. Every Swift FloorTileStyle and WallSlatStyle must be recognized by the web renderer
        for tileStyle in FloorTileStyle.allCases {
            XCTAssertTrue(
                html.contains(tileStyle.rawValue),
                "LiveDisplayHTMLTemplate is missing FloorTileStyle.\(tileStyle.rawValue)"
            )
        }
        for slatStyle in WallSlatStyle.allCases {
            XCTAssertTrue(
                html.contains(slatStyle.rawValue),
                "LiveDisplayHTMLTemplate is missing WallSlatStyle.\(slatStyle.rawValue)"
            )
        }
    }

    func testFloorSnapshotScalesCleanlyAcrossDynamicRosterSizesAndDecorStyles() {
        let loc = LocalizationManager(initialLanguage: .en, bundle: Bundle(for: LiveDisplayTests.self))
        let rosterCounts = [0, 1, 2, 4, 5, 9, 10, 16, 25]

        for count in rosterCounts {
            var shift = ShiftState(
                shiftSessionId: "shift-scale-\(count)",
                shiftDate: "2027-01-01",
                lastResetDate: "2027-01-01",
                lastUnlockedDate: "2027-01-01"
            )
            for i in 0..<count {
                let id = "tech-\(i)"
                shift.technicians[id] = QueuedTechnician(
                    id: id,
                    displayName: "Tech \(i + 1)",
                    presetId: "tech_f_0\((i % 6) + 1)",
                    isClockedIn: true,
                    queueState: .idle,
                    turnPointsTenths: 0,
                    clockInTimeMs: Int64(1000 + i),
                    sequenceId: i + 1
                )
            }

            let altar = OngDiaAltarStyle.allCases[count % OngDiaAltarStyle.allCases.count]
            let fountain = WaterFountainStyle.allCases[count % WaterFountainStyle.allCases.count]
            let snapshot = LiveDisplayPrivacy.buildSnapshot(
                salonName: "Nails by Bebe",
                shiftState: shift,
                stationMap: StationAssignmentMap(),
                renderMode: .live,
                seasonalTheme: .none,
                floorTileStyle: .oakPlank,
                wallSlatStyle: .warmOak,
                ongDiaAltarStyle: altar,
                waterFountainStyle: fountain,
                tapReactionByTechId: [:],
                displayMode: .floorAndRoster,
                interfaceTheme: .warmSpa,
                localization: loc
            )

            guard let floor = snapshot.floor else {
                XCTFail("Expected floor snapshot for roster count \(count)")
                continue
            }
            let expectedNailCount = SalonFloorLayout.nailStationCount(for: max(1, count))
            let expectedPediCount = SalonFloorLayout.pedicureChairCount(for: expectedNailCount)
            XCTAssertEqual(floor.nailStations.count, expectedNailCount)
            XCTAssertEqual(floor.pedicureStations.count, expectedPediCount)
            XCTAssertGreaterThan(floor.roomBounds.w, 0)
            XCTAssertGreaterThan(floor.roomBounds.h, 0)
            XCTAssertFalse(floor.roamNodes.isEmpty)
            XCTAssertEqual(floor.roamNodes.count, floor.roamEdges.count)
            for (nodeIdx, neighbors) in floor.roamEdges.enumerated() {
                XCTAssertFalse(neighbors.isEmpty, "Roam node \(nodeIdx) must have at least one neighbor for count \(count)")
                for target in neighbors {
                    XCTAssertTrue(
                        target >= 0 && target < floor.roamNodes.count,
                        "Roam edge \(nodeIdx)->\(target) out of bounds for count \(count)"
                    )
                }
            }
            XCTAssertEqual(floor.altarSpriteId, altar.spriteId)
            XCTAssertEqual(floor.fountainSpriteId, fountain.spriteId)
        }
    }
}
