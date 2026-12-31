import XCTest
@testable import FairQApp

@MainActor
final class LiveQueueViewModelTests: XCTestCase {
    func testCompleteClientLifecycleAssignWaitingPediTransferFinishAndStationPromotion() {
        var shift = ShiftState()
        shift.technicians["t1"] = QueuedTechnician(id: "t1", displayName: "Bebe", presetId: "tech_f_01")
        shift.technicians["t2"] = QueuedTechnician(id: "t2", displayName: "Johnny", presetId: "tech_m_01")

        let vm = LiveQueueViewModel(
            salonName: "Royal Nail & Spa",
            shiftState: shift,
            furnitureStore: nil,
            characterCache: nil,
            isEphemeral: true
        )
        vm.bellChimeEnabled = false

        // 0 clocked in -> exact empty-state UP NEXT message
        XCTAssertEqual(vm.upNextStatusMessage, "Ready to start — Clock in to begin")

        // Clock in both techs -> UP NEXT is Bebe
        vm.clockIn(techId: "t1", now: Date(timeIntervalSince1970: 1_000))
        vm.clockIn(techId: "t2", now: Date(timeIntervalSince1970: 1_001))
        XCTAssertEqual(vm.upNextStatusMessage, "UP NEXT: Bebe")

        // Assign 2 Separate-Client services to Bebe (Manicure seats at Nail Desk 0; Pedicure queues in Waiting Area!)
        vm.assign(
            to: "t1",
            items: [
                AssignServiceInput(id: "svc-mani", serviceName: "Classic Manicure", priceCents: 2500, stationType: .nailDesk),
                AssignServiceInput(id: "svc-pedi", serviceName: "Deluxe Pedicure", priceCents: 5500, stationType: .pedicure)
            ],
            sameClient: false,
            now: Date(timeIntervalSince1970: 2_000)
        )
        XCTAssertEqual(vm.stationMap.seatsByTechId["t1"], .nailDesk(index: 0))
        XCTAssertEqual(vm.queuedCount(for: "t1"), 1)
        XCTAssertEqual(vm.waitingClientPresetIds.count, 1)
        XCTAssertEqual(vm.upNextStatusMessage, "UP NEXT: Johnny")

        // Transfer queued Pedicure from Bebe to Idle Johnny (keeping 0 pts) -> promotes immediately to Pedicure Chair 0!
        vm.transfer(serviceIds: ["svc-pedi"], from: "t1", to: "t2", keptTenthsByServiceId: ["svc-pedi": 0])
        XCTAssertEqual(vm.stationMap.seatsByTechId["t2"], .pedicureChair(index: 0))
        XCTAssertEqual(vm.waitingClientPresetIds.count, 0)
        XCTAssertEqual(vm.upNextStatusMessage, "Great day, everyone is busy!")

        // Finish both services -> served clients == 2, both return to Idle, seats cleared
        vm.finishActiveService(for: "t1", now: Date(timeIntervalSince1970: 3_000))
        vm.finishActiveService(for: "t2", now: Date(timeIntervalSince1970: 3_100))
        XCTAssertEqual(vm.rosterSnapshot.totalServedClients, 2)
        XCTAssertNil(vm.stationMap.seatsByTechId["t1"])
        XCTAssertNil(vm.stationMap.seatsByTechId["t2"])
        XCTAssertEqual(vm.upNextStatusMessage, "UP NEXT: Bebe") // 2.5 pts < 5.5 pts
    }

    func testAllOnBreakAllDoneStatusMessagesAndFullRosterObscuresFloor() {
        var shift = ShiftState()
        shift.technicians["t1"] = QueuedTechnician(id: "t1", displayName: "Lynn", presetId: "tech_f_02")

        let vm = LiveQueueViewModel(shiftState: shift, furnitureStore: nil, characterCache: nil, isEphemeral: true)
        vm.bellChimeEnabled = false
        vm.clockIn(techId: "t1", now: Date(timeIntervalSince1970: 1_000))

        vm.goOnBreak(techId: "t1", remark: .onBreak, now: Date(timeIntervalSince1970: 2_000))
        XCTAssertEqual(vm.upNextStatusMessage, "All technicians are on break")

        vm.returnFromBreak(techId: "t1", now: Date(timeIntervalSince1970: 2_500))
        vm.goOnBreak(techId: "t1", remark: .doneForTheDay, now: Date(timeIntervalSince1970: 3_000))
        XCTAssertEqual(vm.upNextStatusMessage, "All technicians are done for the day")

        // Tablet Full Roster mode pauses floor at 0 fps
        XCTAssertFalse(vm.isFloorObscured)
        vm.rosterDensity = .full
        XCTAssertTrue(vm.isFloorObscured)
    }

    func testSaveCustomServiceDeduplicatesCaseInsensitively() {
        var shift = ShiftState()
        shift.technicians["t1"] = QueuedTechnician(id: "t1", displayName: "Bebe", presetId: "tech_f_01")
        let vm = LiveQueueViewModel(shiftState: shift, furnitureStore: nil, characterCache: nil, isEphemeral: true)
        vm.bellChimeEnabled = false
        vm.clockIn(techId: "t1")

        let initialCount = vm.catalogServices.count
        vm.assign(
            to: "t1",
            items: [AssignServiceInput(serviceName: "Chrome Powder", priceCents: 2000)],
            sameClient: true,
            saveCustomToCatalog: true
        )
        XCTAssertEqual(vm.catalogServices.count, initialCount + 1)

        // Duplicate with different casing & spaces must NOT create a second catalog entry
        vm.assign(
            to: "t1",
            items: [AssignServiceInput(serviceName: "  chrome powder  ", priceCents: 2000)],
            sameClient: true,
            saveCustomToCatalog: true
        )
        XCTAssertEqual(vm.catalogServices.count, initialCount + 1)
    }

    func testClosedShopFlagTracksClockedInTechsAndDefaultsHideAltarAndFountain() {
        let altarKey = "fairq.ong_dia_altar_style"
        let fountainKey = "fairq.water_fountain_style"
        let prevAltar = UserDefaults.standard.string(forKey: altarKey)
        let prevFountain = UserDefaults.standard.string(forKey: fountainKey)
        UserDefaults.standard.removeObject(forKey: altarKey)
        UserDefaults.standard.removeObject(forKey: fountainKey)
        defer {
            if let prevAltar { UserDefaults.standard.set(prevAltar, forKey: altarKey) } else { UserDefaults.standard.removeObject(forKey: altarKey) }
            if let prevFountain { UserDefaults.standard.set(prevFountain, forKey: fountainKey) } else { UserDefaults.standard.removeObject(forKey: fountainKey) }
        }

        var shift = ShiftState()
        shift.technicians["t1"] = QueuedTechnician(id: "t1", displayName: "Bebe", presetId: "tech_f_01")
        let vm = LiveQueueViewModel(shiftState: shift, furnitureStore: nil, characterCache: nil)
        vm.bellChimeEnabled = false

        XCTAssertEqual(vm.ongDiaAltarStyle, .none)
        XCTAssertEqual(vm.waterFountainStyle, .none)
        XCTAssertFalse(vm.hasClockedInTechnician)

        vm.clockIn(techId: "t1", now: Date(timeIntervalSince1970: 1_000))
        XCTAssertTrue(vm.hasClockedInTechnician)
    }

    func testExactActiveTechnicianCountZeroAndConfiguredTimezoneClockIn() {
        let emptyVM = LiveQueueViewModel(shiftState: ShiftState(), furnitureStore: nil, characterCache: nil, isEphemeral: true)
        emptyVM.bellChimeEnabled = false
        XCTAssertEqual(emptyVM.activeTechnicianCount, 0)

        var shift = ShiftState()
        shift.lateRule = LateRuleConfig(enabled: true, graceMinutes: 30)
        shift.hoursByDay[3] = SalonDayHours(dayOfWeek: 3, isOpen: true, openMinutes: 540, closeMinutes: 1140) // Wed 09:00-19:00
        shift.technicians["early"] = QueuedTechnician(id: "early", displayName: "Early", presetId: "tech_f_01")
        shift.technicians["late"] = QueuedTechnician(id: "late", displayName: "Late", presetId: "tech_f_02")

        let vm = LiveQueueViewModel(shiftState: shift, furnitureStore: nil, characterCache: nil, isEphemeral: true)
        vm.bellChimeEnabled = false
        vm.timezoneIdentifier = "America/Los_Angeles"
        XCTAssertEqual(vm.activeTechnicianCount, 2)

        // Wed Dec 16, 2026 09:05 PST = 17:05 UTC (on time)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let onTimeDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 9, minute: 5))!
        let lateDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 9, minute: 45))!

        vm.clockIn(techId: "early", now: onTimeDate)
        vm.clockIn(techId: "late", now: lateDate)

        XCTAssertFalse(vm.shiftState.technicians["early"]?.isLateActive ?? true)
        XCTAssertTrue(vm.shiftState.technicians["late"]?.isLateActive ?? false)
    }
}
