import XCTest
@testable import FairQApp

final class FloorEngineTests: XCTestCase {
    func testFurnitureSpriteStoreLoadsManifestAnd3DSeatingAssets() throws {
        let store = try FurnitureSpriteStore.fromMainBundle()
        XCTAssertEqual(store.manifest.projection, "dimetric_2_1")
        XCTAssertEqual(store.manifest.outlineHex, "#4A3528")

        let seatingIds = [
            "nail_desk_unit",
            "nail_client_chair",
            "nail_tech_stool",
            "pedicure_chair_basin",
            "pedicure_tech_stool",
            "waiting_massage_chair"
        ]
        for id in seatingIds {
            let sprite = store.sprite(id: id, angle: .sw)
            XCTAssertNotNil(sprite, "Expected furniture sprite \(id) to load")
            XCTAssertGreaterThan(sprite?.image.width ?? 0, 0)
            XCTAssertGreaterThan(sprite?.sizePt.width ?? 0, 0)
        }

        // Verify all room architecture, wall fixture, plant, reception, and aquarium IDs resolve cleanly
        let decorIds: [(String, IsometricAngle)] = [
            ("floor_tile_oak_plank", .se),
            ("waiting_rug_circular", .se),
            ("reception_desk", .sw),
            ("reception_flower_vase", .se),
            ("reception_pos_tablet", .sw),
            ("wall_mirror_oval", .se),
            ("wall_window_sunlit", .se),
            ("wall_frame_botanical_small", .se),
            ("wall_sconce_classic", .se),
            ("wall_sconce_classic", .sw),
            ("wall_art_zen", .sw),
            ("wall_polish_rack", .sw),
            ("plant_potted_monstera", .se),
            ("plant_potted_tall_leafy", .se),
            ("plant_potted_broadleaf", .se),
            ("pedicure_side_caddy", .sw),
            ("fish_tank_cabinet_base", .se),
            ("aquarium_plant_cluster", .se),
            ("altar_ong_dia_rosewood", .se),
            ("altar_ong_dia_honey_oak", .se),
            ("altar_ong_dia_cream_walnut", .se),
            ("fountain_zen_bamboo", .sw),
            ("fountain_lotus_ceramic", .sw),
            ("fountain_terracotta_urn", .sw),
            ("fountain_japanese_zen", .sw),
            ("fountain_karesansui_waterfall", .sw),
            ("fountain_chinese_bamboo", .sw),
            ("fountain_spinning_ball", .sw)
        ]
        for (id, angle) in decorIds {
            XCTAssertNotNil(store.sprite(id: id, angle: angle), "Expected decor sprite \(id) (\(angle.rawValue)) to load")
        }
    }

    func testCharacterSpriteSheetCacheMirroringLRUEvictionAndPooling() throws {
        guard let assetsURL = Bundle.main.url(forResource: "Assets", withExtension: nil) else {
            XCTFail("Assets folder not found in main bundle")
            return
        }
        let cache = try CharacterSpriteSheetCache(assetsRootURL: assetsURL, maxTapReactionEntries: 3)

        // Core sheet + GPU mirroring rules (SE -> SW flipX=true, NW -> NE flipX=true)
        let idleSE = try XCTUnwrap(cache.techSheet(presetId: "tech_f_01", anim: "idle", angle: .se))
        let idleSW = try XCTUnwrap(cache.techSheet(presetId: "tech_f_01", anim: "idle", angle: .sw))
        let workNE = try XCTUnwrap(cache.techSheet(presetId: "tech_f_01", anim: "seated_work", angle: .ne))

        XCTAssertFalse(idleSE.flipX)
        XCTAssertTrue(idleSW.flipX)
        XCTAssertTrue(workNE.flipX)
        XCTAssertEqual(idleSE.frameW, 400)
        XCTAssertEqual(idleSE.frameH, 480)
        XCTAssertEqual(idleSE.sourcePixelRect(for: 3), CGRect(x: 1200, y: 0, width: 400, height: 480))
        XCTAssertNotNil(idleSE.croppedFrame(at: 0))

        // Tap-reaction LRU eviction cap (max 3 entries)
        let reactions = ["wave", "air_kiss", "balloon", "tickled", "dodge"]
        for anim in reactions {
            XCTAssertNotNil(cache.techSheet(presetId: "tech_f_01", anim: anim, angle: .se))
        }
        XCTAssertEqual(cache.cachedTapReactionCount, 3)

        // State-scoped eviction for a specific tech
        cache.evictTech(presetId: "tech_f_01")
        XCTAssertEqual(cache.cachedCoreTechCount, 0)
        XCTAssertEqual(cache.cachedTapReactionCount, 0)

        // Neutral client preset pooling, koi swim sheet, and 2D bust portrait
        let clientPreset = CharacterSpriteSheetCache.pooledClientPresetId(forRootClientGroupId: "root-client-42")
        XCTAssertTrue(CharacterSpriteSheetCache.neutralClientPresetIds.contains(clientPreset))
        XCTAssertNotNil(cache.clientSheet(clientPresetId: clientPreset, anim: "seated_pedi", angle: .sw))
        XCTAssertNotNil(cache.fishSheet(fishId: "fish_gold", angle: .se))
        XCTAssertNotNil(cache.bustAvatar2D(presetId: "tech_m_06"))
    }

    func testProceduralRoomExpansionAndSmartDefaultCamera() {
        // 1 active tech -> 1 nail desk, 1 pedicure chair, 4 waiting chairs
        let layout1 = SalonFloorLayout.build(activeTechnicianCount: 1)
        XCTAssertEqual(layout1.nailStations.count, 1)
        XCTAssertEqual(layout1.pedicureStations.count, 1)
        XCTAssertEqual(layout1.waitingChairs.count, 4)

        // 12 active techs (Standard) -> 12 nail desks, 8 pedicure chairs
        let layout12 = SalonFloorLayout.build(activeTechnicianCount: 12)
        XCTAssertEqual(layout12.nailStations.count, 12)
        XCTAssertEqual(layout12.pedicureStations.count, 8)

        // 25 active techs (Pro max) -> 25 nail desks, 10 pedicure chairs (capped at 10)
        let layout25 = SalonFloorLayout.build(activeTechnicianCount: 25)
        XCTAssertEqual(layout25.nailStations.count, 25)
        XCTAssertEqual(layout25.pedicureStations.count, 10)
        XCTAssertEqual(layout25.waitingChairs.count, 4)

        // Smart Default Camera produces valid scale fitting room inside iPad viewport
        let fit = layout25.smartDefaultCamera(for: CGSize(width: 800, height: 600))
        XCTAssertGreaterThan(fit.scale, 0.2)
        XCTAssertLessThanOrEqual(fit.scale, 2.5)
    }

    func testPedicureOverflowAndStationCompaction() {
        var map = StationAssignmentMap()
        // 4 Nail Desks, 3 Pedicure Chairs
        XCTAssertEqual(map.seat(techId: "t1", stationType: .pedicure, nailStationCount: 4, pedicureChairCount: 3), .pedicureChair(index: 0))
        XCTAssertEqual(map.seat(techId: "t2", stationType: .pedicure, nailStationCount: 4, pedicureChairCount: 3), .pedicureChair(index: 1))
        XCTAssertEqual(map.seat(techId: "t3", stationType: .pedicure, nailStationCount: 4, pedicureChairCount: 3), .pedicureChair(index: 2))
        // 4th pedicure overflows to open Nail Desk 0!
        XCTAssertEqual(map.seat(techId: "t4", stationType: .pedicure, nailStationCount: 4, pedicureChairCount: 3), .pedicureOverflowOnNailDesk(index: 0))
        XCTAssertEqual(map.seat(techId: "t5", stationType: .nailDesk, nailStationCount: 4, pedicureChairCount: 3), .nailDesk(index: 1))

        // Compaction when room shrinks to 3 Nail Desks, 2 Pedicure Chairs:
        // t3 (was pedicureChair 2) overflows into open Nail Desk 2!
        map.compact(newNailCount: 3, newPediCount: 2)
        XCTAssertEqual(map.seatsByTechId["t1"], .pedicureChair(index: 0))
        XCTAssertEqual(map.seatsByTechId["t2"], .pedicureChair(index: 1))
        XCTAssertEqual(map.seatsByTechId["t3"], .pedicureOverflowOnNailDesk(index: 2))
        XCTAssertEqual(map.seatsByTechId["t4"], .pedicureOverflowOnNailDesk(index: 0))
        XCTAssertEqual(map.seatsByTechId["t5"], .nailDesk(index: 1))
    }

    func testAquariumFeedCapGrowthAndBabySpawning() {
        let sim = AquariumSimulation()
        XCTAssertEqual(sim.fishes.count, AquariumSimulation.starterFishCount)
        XCTAssertEqual(sim.fishes.first?.scale, AquariumSimulation.starterScale)

        // 7 feedings allowed per rolling hour; 8th rejected
        let t0: TimeInterval = 10_000
        for i in 0..<AquariumSimulation.maxFeedingsPerHour {
            XCTAssertTrue(sim.feed(at: t0 + Double(i) * 60))
        }
        XCTAssertFalse(sim.feed(at: t0 + 500))
        XCTAssertEqual(sim.remainingFeedingsInCurrentHour(now: t0 + 500), 0)

        // After 1 hour passes, feeding is allowed again
        XCTAssertEqual(sim.remainingFeedingsInCurrentHour(now: t0 + 3601), 1)
        XCTAssertTrue(sim.feed(at: t0 + 3601))

        // Step simulation repeatedly with feedings over several hours to verify growth & baby spawning
        var now = t0 + 8000
        for _ in 0..<25 {
            _ = sim.feed(at: now, pelletCount: 6)
            for _ in 0..<40 {
                sim.step(dt: 0.1)
            }
            now += 3700
        }
        XCTAssertGreaterThan(sim.fishes.count, AquariumSimulation.starterFishCount)
        XCTAssertLessThanOrEqual(sim.fishes.count, AquariumSimulation.maxFishCount)
        XCTAssertTrue(sim.fishes.allSatisfy { $0.scale <= AquariumSimulation.maxScale + 0.001 })
    }

    func testAquariumRestingModeSettlesFishesAtPlantBases() {
        let sim = AquariumSimulation()
        let plantUs = [0.24, 0.54, 0.76]

        // Step in resting mode long enough for all fish to glide to plant bases and stop
        for _ in 0..<180 {
            sim.step(dt: 0.1, isResting: true)
        }

        for fish in sim.fishes {
            XCTAssertEqual(fish.speed, 0, accuracy: 0.001)
            XCTAssertGreaterThanOrEqual(fish.y, 0.76)
            let nearestPlantDist = plantUs.map { abs(fish.x - $0) }.min() ?? 1.0
            XCTAssertLessThanOrEqual(nearestPlantDist, 0.12)
        }
    }

    func testCharacterCacheCoreLRUBoundAndUnusedPresetEviction() throws {
        guard let assetsURL = Bundle.main.url(forResource: "Assets", withExtension: nil) else {
            XCTFail("Assets folder not found in main bundle")
            return
        }
        let cache = try CharacterSpriteSheetCache(
            assetsRootURL: assetsURL,
            maxTapReactionEntries: 3,
            maxCoreTechEntries: 2
        )

        let s1 = try XCTUnwrap(cache.techSheet(presetId: "tech_f_01", anim: "idle", angle: .se))
        let s2 = try XCTUnwrap(cache.techSheet(presetId: "tech_f_02", anim: "idle", angle: .se))
        let s3 = try XCTUnwrap(cache.techSheet(presetId: "tech_f_03", anim: "idle", angle: .se))
        XCTAssertEqual(s1.frames.count, s1.frameCount)
        XCTAssertEqual(s2.frames.count, s2.frameCount)
        XCTAssertEqual(s3.frames.count, s3.frameCount)
        XCTAssertEqual(cache.cachedCoreTechCount, 2)

        cache.evictUnusedTechPresets(keeping: ["tech_f_03"])
        XCTAssertEqual(cache.cachedCoreTechCount, 1)
    }

    func testSalonFloorLayoutPro25AisleClearanceRoamNodesAndMemoization() {
        let a = SalonFloorLayout.build(activeTechnicianCount: 25)
        let b = SalonFloorLayout.build(activeTechnicianCount: 25)
        XCTAssertEqual(a, b)

        // Node 5 (Aquarium NE / Waiting entrance) and Node 8 (Waiting Area West) must be cleanly separated (> 40pt)
        XCTAssertGreaterThan(a.roamNodes.count, 8)
        let dist5to8 = hypot(a.roamNodes[8].x - a.roamNodes[5].x, a.roamNodes[8].y - a.roamNodes[5].y)
        XCTAssertGreaterThan(dist5to8, 40.0)

        // Zero or negative counts clamp gracefully without trapping in StationAssignmentMap
        var map = StationAssignmentMap()
        XCTAssertNil(map.seat(techId: "t1", stationType: .nailDesk, nailStationCount: 0, pedicureChairCount: 0))
    }

    func testAquariumFutureTimestampPruningAndThreadSafety() {
        let sim = AquariumSimulation()
        let futureTime: TimeInterval = 50_000
        XCTAssertTrue(sim.feed(at: futureTime))
        // Clock jumps backward -> future timestamps must be pruned so feeding works immediately
        let earlierTime: TimeInterval = 10_000
        XCTAssertEqual(sim.remainingFeedingsInCurrentHour(now: earlierTime), AquariumSimulation.maxFeedingsPerHour)
        XCTAssertTrue(sim.feed(at: earlierTime))

        let group = DispatchGroup()
        for _ in 0..<4 {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                for _ in 0..<20 {
                    sim.step(dt: 0.05)
                    _ = sim.fishes.count
                }
                group.leave()
            }
        }
        XCTAssertEqual(group.wait(timeout: .now() + 5), .success)
    }
}
