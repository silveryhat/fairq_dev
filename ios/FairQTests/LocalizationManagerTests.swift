import XCTest
@testable import FairQApp

@MainActor
final class LocalizationManagerTests: XCTestCase {
    func testEnAndViPacksLoadWithCompleteKeyParity() {
        let testBundle = Bundle(for: LocalizationManagerTests.self)
        let enPack = LocalizationManager.loadPack(for: .en, bundle: testBundle)
        let viPack = LocalizationManager.loadPack(for: .vi, bundle: testBundle)

        XCTAssertFalse(enPack.isEmpty, "en.json should load in test bundle")
        XCTAssertFalse(viPack.isEmpty, "vi.json should load in test bundle")

        let diff = LocalizationManager.missingKeysBetweenPacks(in: testBundle)
        XCTAssertEqual(diff.missingInVi, [], "vi.json is missing keys present in en.json")
        XCTAssertEqual(diff.missingInEn, [], "en.json is missing keys present in vi.json")
    }

    func testLiveLanguageSwitchingAndStructuredEventRendering() {
        let testBundle = Bundle(for: LocalizationManagerTests.self)
        let manager = LocalizationManager(initialLanguage: .en, bundle: testBundle)

        let event = StructuredEventPayload(
            type: .serviceCompleted,
            parameters: [
                "tech": "Linh",
                "service": "Gel Manicure",
                "price": "$45",
                "pts": "4.5"
            ]
        )

        XCTAssertEqual(
            manager.renderEvent(event),
            "Linh completed Gel Manicure ($45, +4.5 pts)"
        )

        manager.setLanguage(.vi)
        XCTAssertEqual(manager.language, .vi)
        XCTAssertEqual(
            manager.renderEvent(event),
            "Linh đã hoàn tất Gel Manicure ($45, +4.5 điểm)"
        )
    }

    func testAllStructuredEventTypesExistInBothPacks() {
        let testBundle = Bundle(for: LocalizationManagerTests.self)
        let enPack = LocalizationManager.loadPack(for: .en, bundle: testBundle)
        let viPack = LocalizationManager.loadPack(for: .vi, bundle: testBundle)

        for eventType in StructuredEventType.allCases {
            let key = "event.\(eventType.rawValue)"
            XCTAssertNotNil(enPack[key], "Missing \(key) in en.json")
            XCTAssertNotNil(viPack[key], "Missing \(key) in vi.json")
        }
    }

    func testCoreUIAndCustomVietnameseLocalizationKeysResolve() {
        let testBundle = Bundle(for: LocalizationManagerTests.self)
        let manager = LocalizationManager(initialLanguage: .en, bundle: testBundle)

        XCTAssertEqual(manager.string(for: "common.ok"), "OK")
        XCTAssertEqual(manager.string(for: "settings.services.station.nail_desk"), "Nail Desk")
        XCTAssertEqual(manager.string(for: "settings.services.station.pedicure"), "Pedicure Chair")
        XCTAssertEqual(manager.string(for: "auth.use_biometrics"), "Use Face ID / Touch ID")
        XCTAssertEqual(manager.string(for: "portal.profile.pin_mismatch"), "PIN confirmation does not match. Please try again.")

        manager.setLanguage(.vi)
        XCTAssertEqual(manager.string(for: "common.done"), "X")
        XCTAssertEqual(manager.string(for: "floor.aquarium.fed"), "Bống bống bang bang..")
        XCTAssertEqual(manager.string(for: "settings.services.station.nail_desk"), "Bàn làm móng")
        XCTAssertEqual(manager.string(for: "settings.services.station.pedicure"), "Ghế làm chân")
        XCTAssertEqual(manager.string(for: "auth.use_biometrics"), "Dùng Face ID / Touch ID")
    }
}
