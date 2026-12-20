import Foundation

/// Category (A) portable salon backup payload encrypted inside `.fairqbackup` archives
/// and CloudKit/Drive AppData payloads.
public struct PortableSalonBackupPayload: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var sourcePlatform: String
    public var salonName: String
    public var appLanguage: String
    public var lastResetDate: String
    public var cachedTier: SubscriptionTier
    public var pendingDowngradeTier: SubscriptionTier?
    public var cloudBackupEnabled: Bool
    public var cloudKeyMode: BackupKeyMode
    public var ownerAuthMode: OwnerAuthMode
    public var ownerCredentialHash: String
    public var localRecoveryKey: String
    public var shiftState: ShiftState
    public var pinHashesByTechId: [String: String]?

    public init(
        schemaVersion: Int = 1,
        sourcePlatform: String = "ios",
        salonName: String,
        appLanguage: String = "en",
        lastResetDate: String,
        cachedTier: SubscriptionTier = .free,
        pendingDowngradeTier: SubscriptionTier? = nil,
        cloudBackupEnabled: Bool = false,
        cloudKeyMode: BackupKeyMode = .password,
        ownerAuthMode: OwnerAuthMode = .pin6,
        ownerCredentialHash: String,
        localRecoveryKey: String,
        shiftState: ShiftState,
        pinHashesByTechId: [String: String]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.sourcePlatform = sourcePlatform
        self.salonName = salonName
        self.appLanguage = appLanguage
        self.lastResetDate = lastResetDate
        self.cachedTier = cachedTier
        self.pendingDowngradeTier = pendingDowngradeTier
        self.cloudBackupEnabled = cloudBackupEnabled
        self.cloudKeyMode = cloudKeyMode
        self.ownerAuthMode = ownerAuthMode
        self.ownerCredentialHash = ownerCredentialHash
        self.localRecoveryKey = localRecoveryKey
        self.shiftState = shiftState
        self.pinHashesByTechId = pinHashesByTechId
    }
}

/// Generates and decrypts `.fairqbackup` offline encrypted archives staged in an
/// OS-backup-excluded temporary directory (`NSURLIsExcludedFromBackupKey = true`).
public enum OfflineBackupArchiveService {
    public static let exportSubdirectoryName = "FairQBackupExports"

    public static func exportArchive(
        payload: PortableSalonBackupPayload,
        password: String,
        iterations: UInt32 = CryptoEngine.pbkdf2Iterations
    ) throws -> Data {
        let jsonData = try JSONEncoder().encode(payload)
        return try CryptoEngine.encryptBackup(
            plaintext: jsonData,
            secret: password,
            keyMode: .password,
            schemaVersion: UInt16(payload.schemaVersion),
            iterations: iterations
        )
    }

    public static func inspectAndDecryptArchive(
        archiveData: Data,
        secret: String,
        iterations: UInt32 = CryptoEngine.pbkdf2Iterations
    ) throws -> (header: BackupArchiveHeader, payload: PortableSalonBackupPayload) {
        let decrypted = try CryptoEngine.decryptBackup(
            archiveData: archiveData,
            secret: secret,
            iterations: iterations
        )
        let payload = try JSONDecoder().decode(PortableSalonBackupPayload.self, from: decrypted.plaintext)
        return (decrypted.header, payload)
    }

    public static func sanitizedFilename(salonName: String, dateString: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = salonName.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let stem = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        let finalStem = stem.isEmpty ? "FairQSalon" : stem
        return "\(finalStem)_\(dateString).fairqbackup"
    }

    public static func stageTemporaryBackupFile(
        archiveData: Data,
        salonName: String,
        dateString: String,
        fileManager: FileManager = .default
    ) throws -> URL {
        let dir = fileManager.temporaryDirectory.appendingPathComponent(exportSubdirectoryName, isDirectory: true)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        var mutableDir = dir
        var dirValues = URLResourceValues()
        dirValues.isExcludedFromBackup = true
        try mutableDir.setResourceValues(dirValues)

        let fileURL = dir.appendingPathComponent(sanitizedFilename(salonName: salonName, dateString: dateString))
        try archiveData.write(to: fileURL, options: .atomic)

        var mutableFile = fileURL
        var fileValues = URLResourceValues()
        fileValues.isExcludedFromBackup = true
        try mutableFile.setResourceValues(fileValues)
        return fileURL
    }

    public static func cleanupStagedBackupFiles(fileManager: FileManager = .default) {
        let dir = fileManager.temporaryDirectory.appendingPathComponent(exportSubdirectoryName, isDirectory: true)
        if fileManager.fileExists(atPath: dir.path) {
            try? fileManager.removeItem(at: dir)
        }
    }
}
