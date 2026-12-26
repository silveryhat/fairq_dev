import CommonCrypto
import CryptoKit
import Foundation
import Security

/// Key derivation mode authenticated in the versioned backup header (GCM AAD).
public enum BackupKeyMode: UInt8, Codable, Equatable, Sendable {
    /// Offline `.fairqbackup` password or Cloud `passphrase` mode (UTF-8 NFC, spaces/casing preserved).
    case password = 1
    /// Cloud `recovery_key` mode (canonicalized ASCII uppercase with hyphens and spaces stripped).
    case recoveryKey = 2
}

/// Fixed 32-byte big-endian header prepended to every `.fairqbackup` and CloudKit payload
/// and passed verbatim as AES-256-GCM Additional Authenticated Data (AAD).
///
/// Layout (32 bytes total):
/// - [0..7]   Magic: ASCII "FAIRQBKP" (8 bytes)
/// - [8..9]   formatVersion: UInt16 big-endian (currently 1)
/// - [10..11] schemaVersion: UInt16 big-endian (currently 1)
/// - [12]     keyMode: UInt8 (1 = password/passphrase, 2 = recovery_key)
/// - [13..15] reserved: 3 zero bytes (0x00, 0x00, 0x00)
/// - [16..31] salt: 16-byte CSPRNG per-archive PBKDF2 salt
public struct BackupArchiveHeader: Equatable, Sendable {
    public static let magic = Data("FAIRQBKP".utf8)
    public static let byteLength = 32
    public static let currentFormatVersion: UInt16 = 1
    public static let currentSchemaVersion: UInt16 = 1

    public let formatVersion: UInt16
    public let schemaVersion: UInt16
    public let keyMode: BackupKeyMode
    public let salt: Data

    public init(
        formatVersion: UInt16 = currentFormatVersion,
        schemaVersion: UInt16 = currentSchemaVersion,
        keyMode: BackupKeyMode,
        salt: Data
    ) throws {
        guard salt.count == CryptoEngine.saltLengthBytes else {
            throw CryptoEngineError.invalidSaltLength
        }
        self.formatVersion = formatVersion
        self.schemaVersion = schemaVersion
        self.keyMode = keyMode
        self.salt = salt
    }

    public func serialize() -> Data {
        var data = Data(capacity: Self.byteLength)
        data.append(Self.magic)
        var fmtBE = formatVersion.bigEndian
        var schBE = schemaVersion.bigEndian
        withUnsafeBytes(of: &fmtBE) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &schBE) { data.append(contentsOf: $0) }
        data.append(keyMode.rawValue)
        data.append(contentsOf: [0x00, 0x00, 0x00])
        data.append(salt)
        return data
    }

    public static func parse(from data: Data) throws -> BackupArchiveHeader {
        guard data.count >= Self.byteLength else {
            throw CryptoEngineError.truncatedArchive
        }
        // Rebase to 0-based storage so Data slices (startIndex != 0) never trap or misread offsets.
        let bytes = data.startIndex == 0 ? data : Data(data)
        let magicSlice = bytes.subdata(in: 0..<8)
        guard magicSlice == Self.magic else {
            throw CryptoEngineError.invalidMagic
        }

        let fmtVersion = (UInt16(bytes[8]) << 8) | UInt16(bytes[9])
        let schVersion = (UInt16(bytes[10]) << 8) | UInt16(bytes[11])

        guard fmtVersion >= 1 && fmtVersion <= Self.currentFormatVersion else {
            throw CryptoEngineError.unsupportedFormatVersion(fmtVersion)
        }
        guard schVersion >= 1 && schVersion <= Self.currentSchemaVersion else {
            throw CryptoEngineError.unsupportedSchemaVersion(schVersion)
        }
        guard let mode = BackupKeyMode(rawValue: bytes[12]) else {
            throw CryptoEngineError.invalidKeyMode(bytes[12])
        }
        guard bytes[13] == 0 && bytes[14] == 0 && bytes[15] == 0 else {
            throw CryptoEngineError.invalidReservedHeaderBytes
        }

        let salt = bytes.subdata(in: 16..<32)
        return try BackupArchiveHeader(
            formatVersion: fmtVersion,
            schemaVersion: schVersion,
            keyMode: mode,
            salt: salt
        )
    }
}

public enum CryptoEngineError: Error, Equatable {
    case randomGenerationFailed(OSStatus)
    case invalidSecret
    case invalidSaltLength
    case invalidNonceLength
    case keyDerivationFailed(Int32)
    case truncatedArchive
    case invalidMagic
    case unsupportedFormatVersion(UInt16)
    case unsupportedSchemaVersion(UInt16)
    case invalidKeyMode(UInt8)
    case invalidReservedHeaderBytes
    case invalidHashFormat
    case encryptionFailed
    case decryptionFailed
}

/// Cross-platform cryptographic engine for FairQ (iOS CommonCrypto/CryptoKit <-> Android JCE parity).
/// Locked parameters:
/// - PBKDF2-HMAC-SHA256: 600,000 iterations, 256-bit (32-byte) key, UTF-8 NFC secret encoding.
/// - AES-256-GCM: 12-byte CSPRNG nonce, 16-byte authentication tag, 32-byte versioned header in AAD.
public enum CryptoEngine {
    public static let pbkdf2Iterations: UInt32 = 600_000
    /// Lower bound rejects trivial downgrade hashes (e.g. 1 iteration) while permitting fast 1,000-iteration test vectors.
    public static let minVerifiedPBKDF2Iterations: UInt32 = 1_000
    /// Upper bound prevents crafted credential hashes from causing a multi-hour CPU DoS.
    public static let maxVerifiedPBKDF2Iterations: UInt32 = 5_000_000
    public static let keyLengthBytes: Int = 32
    public static let saltLengthBytes: Int = 16
    public static let nonceLengthBytes: Int = 12
    public static let gcmTagLengthBytes: Int = 16

    // MARK: - CSPRNG

    public static func randomBytes(count: Int) throws -> Data {
        guard count >= 0 else {
            throw CryptoEngineError.invalidSecret
        }
        guard count > 0 else {
            return Data()
        }
        var bytes = Data(count: count)
        let status: OSStatus = bytes.withUnsafeMutableBytes { ptr in
            guard let baseAddress = ptr.baseAddress else {
                return errSecParam
            }
            return SecRandomCopyBytes(kSecRandomDefault, count, baseAddress)
        }
        guard status == errSecSuccess else {
            throw CryptoEngineError.randomGenerationFailed(status)
        }
        return bytes
    }

    /// Generates a 120-bit CSPRNG Local Recovery Key encoded as 24 RFC-4648 Base32 characters
    /// formatted in 6 hyphenated groups of 4: `XXXX-XXXX-XXXX-XXXX-XXXX-XXXX`.
    public static func generateLocalRecoveryKey() throws -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        let bytes = try randomBytes(count: 15) // 120 bits -> 24 Base32 chars exact
        var chars: [Character] = []
        chars.reserveCapacity(24)

        var bitBuffer: UInt32 = 0
        var bitsInBuffer = 0
        for byte in bytes {
            bitBuffer = (bitBuffer << 8) | UInt32(byte)
            bitsInBuffer += 8
            while bitsInBuffer >= 5 {
                bitsInBuffer -= 5
                let index = Int((bitBuffer >> bitsInBuffer) & 0x1F)
                chars.append(alphabet[index])
            }
        }

        var groups: [String] = []
        for start in stride(from: 0, to: chars.count, by: 4) {
            groups.append(String(chars[start..<min(start + 4, chars.count)]))
        }
        return groups.joined(separator: "-")
    }

    // MARK: - PBKDF2-HMAC-SHA256

    public static func deriveKey(
        secretUTF8: Data,
        salt: Data,
        iterations: UInt32 = pbkdf2Iterations,
        keyLength: Int = keyLengthBytes
    ) throws -> Data {
        guard !secretUTF8.isEmpty else {
            throw CryptoEngineError.invalidSecret
        }
        guard salt.count == saltLengthBytes else {
            throw CryptoEngineError.invalidSaltLength
        }
        guard iterations > 0 && iterations <= maxVerifiedPBKDF2Iterations else {
            throw CryptoEngineError.keyDerivationFailed(Int32(kCCParamError))
        }
        guard keyLength > 0 else {
            throw CryptoEngineError.keyDerivationFailed(Int32(kCCParamError))
        }

        var derivedKey = Data(count: keyLength)
        let status = derivedKey.withUnsafeMutableBytes { derivedPtr in
            secretUTF8.withUnsafeBytes { passwordPtr in
                salt.withUnsafeBytes { saltPtr in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordPtr.baseAddress?.assumingMemoryBound(to: Int8.self),
                        secretUTF8.count,
                        saltPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        iterations,
                        derivedPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        keyLength
                    )
                }
            }
        }
        guard status == kCCSuccess else {
            zeroize(&derivedKey)
            throw CryptoEngineError.keyDerivationFailed(status)
        }
        return derivedKey
    }

    // MARK: - Salted Credential Hashing (Owner PIN/Passcode & Tech 4-digit PIN)

    /// Produces a cross-platform portable hash string: `pbkdf2_sha256$<iterations>$<base64_salt>$<base64_dk>`
    public static func hashCredential(
        _ credential: String,
        salt: Data? = nil,
        iterations: UInt32 = pbkdf2Iterations
    ) throws -> String {
        let normalized = credential.precomposedStringWithCanonicalMapping
        guard !normalized.isEmpty, var secretData = normalized.data(using: .utf8) else {
            throw CryptoEngineError.invalidSecret
        }
        defer { zeroize(&secretData) }
        let actualSalt = try salt ?? randomBytes(count: saltLengthBytes)
        var dk = try deriveKey(secretUTF8: secretData, salt: actualSalt, iterations: iterations)
        defer { zeroize(&dk) }
        return "pbkdf2_sha256$\(iterations)$\(actualSalt.base64EncodedString())$\(dk.base64EncodedString())"
    }

    public static func verifyCredential(_ credential: String, against encodedHash: String) throws -> Bool {
        let parts = encodedHash.split(separator: "$", omittingEmptySubsequences: false)
        guard parts.count == 4,
              parts[0] == "pbkdf2_sha256",
              let iterations = UInt32(parts[1]),
              iterations >= minVerifiedPBKDF2Iterations,
              iterations <= maxVerifiedPBKDF2Iterations,
              let salt = Data(base64Encoded: String(parts[2])),
              let expectedDK = Data(base64Encoded: String(parts[3])),
              expectedDK.count == keyLengthBytes else {
            throw CryptoEngineError.invalidHashFormat
        }
        let normalized = credential.precomposedStringWithCanonicalMapping
        guard !normalized.isEmpty, var secretData = normalized.data(using: .utf8) else {
            return false
        }
        defer { zeroize(&secretData) }
        var actualDK = try deriveKey(secretUTF8: secretData, salt: salt, iterations: iterations)
        defer { zeroize(&actualDK) }
        return constantTimeEqual(actualDK, expectedDK)
    }

    public static func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        var diff: UInt8 = 0
        for (a, b) in zip(lhs, rhs) {
            diff |= (a ^ b)
        }
        return diff == 0
    }

    // MARK: - Backup Archive Encryption / Decryption (.fairqbackup & CloudKit)

    public static func inspectHeader(of archiveData: Data) throws -> BackupArchiveHeader {
        try BackupArchiveHeader.parse(from: archiveData)
    }

    /// Encrypts plaintext into `[32B Header (AAD)] || [12B Nonce] || [Ciphertext] || [16B GCM Tag]`.
    public static func encryptBackup(
        plaintext: Data,
        secret: String,
        keyMode: BackupKeyMode,
        schemaVersion: UInt16 = BackupArchiveHeader.currentSchemaVersion,
        salt: Data? = nil,
        nonce: Data? = nil,
        iterations: UInt32 = pbkdf2Iterations
    ) throws -> Data {
        guard schemaVersion >= 1 && schemaVersion <= BackupArchiveHeader.currentSchemaVersion else {
            throw CryptoEngineError.unsupportedSchemaVersion(schemaVersion)
        }
        var secretUTF8 = try normalizedSecretData(secret, for: keyMode)
        defer { zeroize(&secretUTF8) }
        let actualSalt = try salt ?? randomBytes(count: saltLengthBytes)
        let actualNonce = try nonce ?? randomBytes(count: nonceLengthBytes)
        guard actualNonce.count == nonceLengthBytes else {
            throw CryptoEngineError.invalidNonceLength
        }

        let header = try BackupArchiveHeader(
            formatVersion: BackupArchiveHeader.currentFormatVersion,
            schemaVersion: schemaVersion,
            keyMode: keyMode,
            salt: actualSalt
        )
        let headerBytes = header.serialize()

        var keyData = try deriveKey(secretUTF8: secretUTF8, salt: actualSalt, iterations: iterations)
        defer { zeroize(&keyData) }
        let symmetricKey = SymmetricKey(data: keyData)
        let gcmNonce = try AES.GCM.Nonce(data: actualNonce)

        let sealedBox: AES.GCM.SealedBox
        do {
            sealedBox = try AES.GCM.seal(
                plaintext,
                using: symmetricKey,
                nonce: gcmNonce,
                authenticating: headerBytes
            )
        } catch {
            throw CryptoEngineError.encryptionFailed
        }

        var archive = Data(capacity: headerBytes.count + nonceLengthBytes + sealedBox.ciphertext.count + gcmTagLengthBytes)
        archive.append(headerBytes)
        archive.append(actualNonce)
        archive.append(sealedBox.ciphertext)
        archive.append(sealedBox.tag)
        return archive
    }

    public static func decryptBackup(
        archiveData: Data,
        secret: String,
        iterations: UInt32 = pbkdf2Iterations
    ) throws -> (header: BackupArchiveHeader, plaintext: Data) {
        let minLength = BackupArchiveHeader.byteLength + nonceLengthBytes + gcmTagLengthBytes
        guard archiveData.count >= minLength else {
            throw CryptoEngineError.truncatedArchive
        }

        // Rebase to 0-based storage so Data slices (startIndex != 0) never trap or misread offsets.
        let bytes = archiveData.startIndex == 0 ? archiveData : Data(archiveData)
        let header = try BackupArchiveHeader.parse(from: bytes)
        let headerBytes = bytes.subdata(in: 0..<BackupArchiveHeader.byteLength)
        let nonceStart = BackupArchiveHeader.byteLength
        let nonceEnd = nonceStart + nonceLengthBytes
        let tagStart = bytes.count - gcmTagLengthBytes

        let nonceData = bytes.subdata(in: nonceStart..<nonceEnd)
        let ciphertext = bytes.subdata(in: nonceEnd..<tagStart)
        let tag = bytes.subdata(in: tagStart..<bytes.count)

        var secretUTF8 = try normalizedSecretData(secret, for: header.keyMode)
        defer { zeroize(&secretUTF8) }
        var keyData = try deriveKey(secretUTF8: secretUTF8, salt: header.salt, iterations: iterations)
        defer { zeroize(&keyData) }
        let symmetricKey = SymmetricKey(data: keyData)

        do {
            let gcmNonce = try AES.GCM.Nonce(data: nonceData)
            let sealedBox = try AES.GCM.SealedBox(nonce: gcmNonce, ciphertext: ciphertext, tag: tag)
            let plaintext = try AES.GCM.open(sealedBox, using: symmetricKey, authenticating: headerBytes)
            return (header, plaintext)
        } catch {
            throw CryptoEngineError.decryptionFailed
        }
    }

    private static func zeroize(_ data: inout Data) {
        guard !data.isEmpty else { return }
        data.resetBytes(in: 0..<data.count)
    }

    private static func normalizedSecretData(_ secret: String, for mode: BackupKeyMode) throws -> Data {
        let normalized: String?
        switch mode {
        case .password:
            normalized = TextNormalizer.normalizeBackupPassword(secret)
        case .recoveryKey:
            normalized = TextNormalizer.canonicalizeRecoveryKey(secret)
        }
        guard let valid = normalized, let data = valid.data(using: .utf8), !data.isEmpty else {
            throw CryptoEngineError.invalidSecret
        }
        return data
    }
}
