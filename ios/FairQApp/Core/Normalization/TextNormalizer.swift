import Foundation

/// Cross-platform text normalization rules matching `shared/nail_salon_fairq_spec.txt` Section 1.
public enum TextNormalizer {
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    /// Normalizes single-line text (Salon names, Technician names, Service names, optional addresses).
    /// Replaces line breaks with spaces, trims leading/trailing whitespace, applies UTF-8 NFC normalization,
    /// and returns `nil` when empty or whitespace-only.
    public static func normalizeSingleLine(_ input: String) -> String? {
        let lineBreaksAsSpaces = input
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\u{0085}", with: " ")
            .replacingOccurrences(of: "\u{2028}", with: " ")
            .replacingOccurrences(of: "\u{2029}", with: " ")

        let trimmed = lineBreaksAsSpaces.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.precomposedStringWithCanonicalMapping
    }

    /// Normalizes Backup Passwords and Cloud Passphrases.
    /// Rejects empty or whitespace-only inputs, but preserves exact internal/leading/trailing spaces and casing
    /// after UTF-8 NFC normalization.
    public static func normalizeBackupPassword(_ input: String) -> String? {
        let nfc = input.precomposedStringWithCanonicalMapping
        guard !nfc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return nfc
    }

    /// Canonicalizes a Local Recovery Key for verification and PBKDF2 key derivation.
    /// Strips hyphens and spaces, applies UTF-8 NFC normalization, and uppercases using POSIX locale
    /// so regional case-folding rules (e.g. Turkish dotted/dotless 'i') never alter ASCII keys.
    public static func canonicalizeRecoveryKey(_ input: String) -> String? {
        let stripped = input
            .precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !stripped.isEmpty else { return nil }
        return stripped.uppercased(with: posixLocale)
    }

    /// Parses a non-negative dollar amount (e.g. "35", "35.5", "35.50", "$40.00") into integer cents.
    /// Rejects non-numeric characters, negative numbers, multiple decimal points, > 2 decimal digits,
    /// and amounts exceeding $10,000.00.
    public static func parsePriceCents(_ input: String) -> Int? {
        let cleaned = input
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
        guard !cleaned.isEmpty else { return nil }

        let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }

        let wholePart = parts[0]
        let fracPart = parts.count == 2 ? parts[1] : ""
        guard !wholePart.isEmpty || !fracPart.isEmpty else { return nil }
        guard wholePart.allSatisfy(\.isNumber),
              fracPart.allSatisfy(\.isNumber),
              fracPart.count <= 2 else {
            return nil
        }

        let dollars: Int
        if wholePart.isEmpty {
            dollars = 0
        } else if let parsedDollars = Int(wholePart), parsedDollars <= 10_000 {
            dollars = parsedDollars
        } else {
            return nil
        }

        let cents: Int
        switch fracPart.count {
        case 0:
            cents = 0
        case 1:
            guard let digit = Int(fracPart) else { return nil }
            cents = digit * 10
        default:
            guard let twoDigits = Int(fracPart) else { return nil }
            cents = twoDigits
        }

        let total = dollars * 100 + cents
        return total <= 1_000_000 ? total : nil
    }
}
