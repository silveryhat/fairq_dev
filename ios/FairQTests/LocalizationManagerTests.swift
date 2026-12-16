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
}
