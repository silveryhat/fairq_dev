import XCTest
@testable import FairQApp

final class TextNormalizerTests: XCTestCase {
    func testSingleLineNormalizesNewlinesTrimsAndNFC() {
        // Decomposed NFD Vietnamese "Tiệm Nail Spa" (e + circumflex + dot below) -> must normalize to NFC
        let nfd = "  Tie\u{0302}\u{0323}m\nNail\r\nSpa  "
        let normalized = TextNormalizer.normalizeSingleLine(nfd)
        XCTAssertEqual(normalized, "Ti\u{1EC7}m Nail Spa")
    }

    func testSingleLineBlankReturnsNil() {
        XCTAssertNil(TextNormalizer.normalizeSingleLine(""))
        XCTAssertNil(TextNormalizer.normalizeSingleLine("   \n\t\r\n  "))
    }

    func testBackupPasswordPreservesSpacesAndCasingInNFC() {
        let nfdPassword = "  My Pa\u{0300}ssword  "
        let normalized = TextNormalizer.normalizeBackupPassword(nfdPassword)
        XCTAssertEqual(normalized, "  My P\u{00E0}ssword  ")
    }

    func testBackupPasswordRejectsEmptyOrWhitespaceOnly() {
        XCTAssertNil(TextNormalizer.normalizeBackupPassword(""))
        XCTAssertNil(TextNormalizer.normalizeBackupPassword("   \t\n  "))
    }

    func testRecoveryKeyCanonicalizesStrippingHyphensSpacesAndUppercases() {
        XCTAssertEqual(
            TextNormalizer.canonicalizeRecoveryKey("ab12-cd34 ef56-gh78"),
            "AB12CD34EF56GH78"
        )
        XCTAssertEqual(
            TextNormalizer.canonicalizeRecoveryKey("  9x0y-1z2w  "),
            "9X0Y1Z2W"
        )
        // Strips Unicode em-dash/en-dash & newlines from pasted keys
        XCTAssertEqual(
            TextNormalizer.canonicalizeRecoveryKey("ab12\u{2014}cd34\nef56\u{2013}gh78"),
            "AB12CD34EF56GH78"
        )
    }

    func testRecoveryKeyBlankOrOnlySeparatorsReturnsNil() {
        XCTAssertNil(TextNormalizer.canonicalizeRecoveryKey("  -- -  "))
    }

    func testParsePriceCentsValidAndInvalidInputs() {
        XCTAssertEqual(TextNormalizer.parsePriceCents("35"), 3500)
        XCTAssertEqual(TextNormalizer.parsePriceCents("$40.5"), 4050)
        XCTAssertEqual(TextNormalizer.parsePriceCents("$ 40.00"), 4000)
        XCTAssertEqual(TextNormalizer.parsePriceCents(" 1,250.75 "), 125_075)
        XCTAssertEqual(TextNormalizer.parsePriceCents(".50"), 50)
        XCTAssertEqual(TextNormalizer.parsePriceCents("0"), 0)

        XCTAssertNil(TextNormalizer.parsePriceCents(""))
        XCTAssertNil(TextNormalizer.parsePriceCents("abc"))
        XCTAssertNil(TextNormalizer.parsePriceCents("-10"))
        XCTAssertNil(TextNormalizer.parsePriceCents("35,50"))
        XCTAssertNil(TextNormalizer.parsePriceCents("4$5"))
        XCTAssertNil(TextNormalizer.parsePriceCents("12.3.4"))
        XCTAssertNil(TextNormalizer.parsePriceCents("12.345"))
        XCTAssertNil(TextNormalizer.parsePriceCents("999999"))
    }
}
