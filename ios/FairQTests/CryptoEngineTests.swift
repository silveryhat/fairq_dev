import XCTest
@testable import FairQApp

final class CryptoEngineTests: XCTestCase {
    private struct GoldenVectorsManifest: Decodable {
        struct ArchiveSpec: Decodable {
            let file: String
            let keyMode: UInt8
            let secretNfd: String?
            let secretNfc: String?
            let secretRaw: String?
            let secretCanonical: String?
            let saltHex: String
            let nonceHex: String

            enum CodingKeys: String, CodingKey {
                case file
                case keyMode = "key_mode"
                case secretNfd = "secret_nfd"
                case secretNfc = "secret_nfc"
                case secretRaw = "secret_raw"
                case secretCanonical = "secret_canonical"
                case saltHex = "salt_hex"
                case nonceHex = "nonce_hex"
            }
        }

        struct PinHashSpec: Decodable {
            let label: String
            let credential: String
            let saltHex: String
            let iterations: UInt32
            let encodedHash: String

            enum CodingKeys: String, CodingKey {
                case label
                case credential
                case saltHex = "salt_hex"
                case iterations
                case encodedHash = "encoded_hash"
            }
        }

        let formatVersion: UInt16
        let schemaVersion: UInt16
        let pbkdf2Iterations: UInt32
        let expectedPayloadFile: String
        let archives: [String: ArchiveSpec]
        let pinHashes: [PinHashSpec]

        enum CodingKeys: String, CodingKey {
            case formatVersion = "format_version"
            case schemaVersion = "schema_version"
            case pbkdf2Iterations = "pbkdf2_iterations"
            case expectedPayloadFile = "expected_payload_file"
            case archives
            case pinHashes = "pin_hashes"
        }
    }

    private func cryptoVectorsDirectory() throws -> URL {
        let bundle = Bundle(for: CryptoEngineTests.self)
        if let url = bundle.url(forResource: "crypto_vectors", withExtension: "json", subdirectory: "test_vectors/crypto") {
            return url.deletingLastPathComponent()
        }
        if let url = bundle.url(forResource: "crypto_vectors", withExtension: "json") {
            return url.deletingLastPathComponent()
        }
        throw XCTSkip("Golden crypto test_vectors/crypto bundle resources not found")
    }

    private func dataFromHex(_ hex: String) -> Data {
        var data = Data(capacity: hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex {
            let nextIndex = hex.index(index, offsetBy: 2)
            let byte = UInt8(hex[index..<nextIndex], radix: 16)!
            data.append(byte)
            index = nextIndex
        }
        return data
    }

    func testBackupEncryptionRoundTripAndAadTamperRejection() throws {
        let plaintext = Data("{\"salon\":\"FairQ Spa\"}".utf8)
        let password = "  My Secret Pass 2026  "

        let archive = try CryptoEngine.encryptBackup(
            plaintext: plaintext,
            secret: password,
            keyMode: .password,
            iterations: 1_000
        )

        let header = try CryptoEngine.inspectHeader(of: archive)
        XCTAssertEqual(header.formatVersion, BackupArchiveHeader.currentFormatVersion)
        XCTAssertEqual(header.schemaVersion, BackupArchiveHeader.currentSchemaVersion)
        XCTAssertEqual(header.keyMode, .password)

        let decrypted = try CryptoEngine.decryptBackup(archiveData: archive, secret: password, iterations: 1_000)
        XCTAssertEqual(decrypted.plaintext, plaintext)

        // Wrong password (trimmed spaces must NOT match)
        XCTAssertThrowsError(
            try CryptoEngine.decryptBackup(archiveData: archive, secret: "My Secret Pass 2026", iterations: 1_000)
        ) { error in
            XCTAssertEqual(error as? CryptoEngineError, .decryptionFailed)
        }

        // Tamper with header AAD (flip keyMode byte from 1 -> 2)
        var tamperedMode = archive
        tamperedMode[12] = BackupKeyMode.recoveryKey.rawValue
        XCTAssertThrowsError(
            try CryptoEngine.decryptBackup(archiveData: tamperedMode, secret: password, iterations: 1_000)
        ) { error in
            XCTAssertEqual(error as? CryptoEngineError, .decryptionFailed)
        }

        // Tamper with ciphertext byte -> GCM tag rejects
        var tamperedCiphertext = archive
        tamperedCiphertext[BackupArchiveHeader.byteLength + CryptoEngine.nonceLengthBytes] ^= 0xFF
        XCTAssertThrowsError(
            try CryptoEngine.decryptBackup(archiveData: tamperedCiphertext, secret: password, iterations: 1_000)
        ) { error in
            XCTAssertEqual(error as? CryptoEngineError, .decryptionFailed)
        }

        // Future schema version rejected cleanly on header inspection
        var futureSchema = archive
        futureSchema[10] = 0x00
        futureSchema[11] = 0x09
        XCTAssertThrowsError(try CryptoEngine.inspectHeader(of: futureSchema)) { error in
            XCTAssertEqual(error as? CryptoEngineError, .unsupportedSchemaVersion(9))
        }

        // Non-zero-based Data slice must parse & decrypt cleanly without crashing
        let prefixed = Data([0xAA, 0xBB, 0xCC, 0xDD]) + archive
        let slice = prefixed.dropFirst(4)
        XCTAssertEqual(slice.startIndex, 4)
        let sliceHeader = try CryptoEngine.inspectHeader(of: slice)
        XCTAssertEqual(sliceHeader, header)
        let sliceDecrypted = try CryptoEngine.decryptBackup(archiveData: slice, secret: password, iterations: 1_000)
        XCTAssertEqual(sliceDecrypted.plaintext, plaintext)
    }

    func testRandomBytesZeroAndCredentialIterationBounds() throws {
        XCTAssertEqual(try CryptoEngine.randomBytes(count: 0), Data())
        XCTAssertThrowsError(try CryptoEngine.randomBytes(count: -1))

        let saltB64 = Data(repeating: 0x01, count: 16).base64EncodedString()
        let dkB64 = Data(repeating: 0x02, count: 32).base64EncodedString()
        // Downgrade hash (1 iteration) rejected
        XCTAssertThrowsError(try CryptoEngine.verifyCredential("123456", against: "pbkdf2_sha256$1$\(saltB64)$\(dkB64)")) { error in
            XCTAssertEqual(error as? CryptoEngineError, .invalidHashFormat)
        }
        // Extreme iteration DoS hash rejected
        XCTAssertThrowsError(try CryptoEngine.verifyCredential("123456", against: "pbkdf2_sha256$99999999$\(saltB64)$\(dkB64)")) { error in
            XCTAssertEqual(error as? CryptoEngineError, .invalidHashFormat)
        }
    }

    func testLocalRecoveryKeyGenerationFormatAndCanonicalization() throws {
        let key1 = try CryptoEngine.generateLocalRecoveryKey()
        let key2 = try CryptoEngine.generateLocalRecoveryKey()
        XCTAssertNotEqual(key1, key2)

        let groups = key1.split(separator: "-")
        XCTAssertEqual(groups.count, 6)
        XCTAssertTrue(groups.allSatisfy { $0.count == 4 })

        let canonical = TextNormalizer.canonicalizeRecoveryKey(key1.lowercased().replacingOccurrences(of: "-", with: " "))
        XCTAssertEqual(canonical?.count, 24)
        XCTAssertEqual(canonical, key1.replacingOccurrences(of: "-", with: ""))
    }

    func testGoldenCryptoVectorsByteForByteCrossPlatformParity() throws {
        let dir = try cryptoVectorsDirectory()
        let manifestData = try Data(contentsOf: dir.appendingPathComponent("crypto_vectors.json"))
        let manifest = try JSONDecoder().decode(GoldenVectorsManifest.self, from: manifestData)
        let expectedPayload = try Data(contentsOf: dir.appendingPathComponent(manifest.expectedPayloadFile))

        XCTAssertEqual(manifest.pbkdf2Iterations, CryptoEngine.pbkdf2Iterations)

        // 1. Password-mode golden archive (full 600,000 iterations, NFD -> NFC, preserve spaces)
        let pwSpec = try XCTUnwrap(manifest.archives["password"])
        let pwArchive = try Data(contentsOf: dir.appendingPathComponent(pwSpec.file))
        let pwSecretNfd = try XCTUnwrap(pwSpec.secretNfd)

        let pwDecrypted = try CryptoEngine.decryptBackup(archiveData: pwArchive, secret: pwSecretNfd)
        XCTAssertEqual(pwDecrypted.header.keyMode, .password)
        XCTAssertEqual(pwDecrypted.plaintext, expectedPayload)

        let pwReencrypted = try CryptoEngine.encryptBackup(
            plaintext: expectedPayload,
            secret: pwSecretNfd,
            keyMode: .password,
            salt: dataFromHex(pwSpec.saltHex),
            nonce: dataFromHex(pwSpec.nonceHex)
        )
        XCTAssertEqual(pwReencrypted, pwArchive)

        // 2. Recovery-key-mode golden archive (full 600,000 iterations, canonicalized)
        let rkSpec = try XCTUnwrap(manifest.archives["recovery_key"])
        let rkArchive = try Data(contentsOf: dir.appendingPathComponent(rkSpec.file))
        let rkSecretRaw = try XCTUnwrap(rkSpec.secretRaw)

        let rkDecrypted = try CryptoEngine.decryptBackup(archiveData: rkArchive, secret: rkSecretRaw)
        XCTAssertEqual(rkDecrypted.header.keyMode, .recoveryKey)
        XCTAssertEqual(rkDecrypted.plaintext, expectedPayload)

        let rkReencrypted = try CryptoEngine.encryptBackup(
            plaintext: expectedPayload,
            secret: rkSecretRaw,
            keyMode: .recoveryKey,
            salt: dataFromHex(rkSpec.saltHex),
            nonce: dataFromHex(rkSpec.nonceHex)
        )
        XCTAssertEqual(rkReencrypted, rkArchive)

        // 3. Salted PBKDF2-HMAC-SHA256 PIN / Passcode hash vectors (full 600,000 iterations)
        for pinSpec in manifest.pinHashes {
            XCTAssertTrue(
                try CryptoEngine.verifyCredential(pinSpec.credential, against: pinSpec.encodedHash),
                "Failed verifying golden vector \(pinSpec.label)"
            )
            XCTAssertFalse(
                try CryptoEngine.verifyCredential(pinSpec.credential + "x", against: pinSpec.encodedHash)
            )
            let reproduced = try CryptoEngine.hashCredential(
                pinSpec.credential,
                salt: dataFromHex(pinSpec.saltHex),
                iterations: pinSpec.iterations
            )
            XCTAssertEqual(reproduced, pinSpec.encodedHash, "Byte-for-byte mismatch for \(pinSpec.label)")
        }
    }
}
