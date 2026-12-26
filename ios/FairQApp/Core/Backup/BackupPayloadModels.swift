import Foundation

/// Extensible salon settings snapshot embedded in `PortableSalonBackupPayload`.
/// Stores raw strings + an open `extraSettings` dictionary so future features/settings are backed up
/// automatically and restore cleanly across app versions without breaking `Codable` decoding.
public struct BackupSalonSettings: Codable, Equatable, Sendable {
    public var salonAddress: String?
    public var timezoneIdentifier: String?
    public var floorPresetMode: String?
    public var uiTheme: String?
    public var seasonalTheme: String?
    public var uniformMode: String?
    public var uniformColorHex: String?
    public var floorTileStyle: String?
    public var wallSlatStyle: String?
    public var ongDiaAltarStyle: String?
    public var waterFountainStyle: String?
    public var appointmentReductionPct: Int?
    public var bellChimeEnabled: Bool?
    public var rosterDensity: String?
    /// Open key-value bag for future feature settings (persisted in `salon_config.extra_settings_json`).
    public var extraSettings: [String: String]?

    public init(
        salonAddress: String? = nil,
        timezoneIdentifier: String? = nil,
        floorPresetMode: String? = nil,
        uiTheme: String? = nil,
        seasonalTheme: String? = nil,
        uniformMode: String? = nil,
        uniformColorHex: String? = nil,
        floorTileStyle: String? = nil,
        wallSlatStyle: String? = nil,
        ongDiaAltarStyle: String? = nil,
        waterFountainStyle: String? = nil,
        appointmentReductionPct: Int? = nil,
        bellChimeEnabled: Bool? = nil,
        rosterDensity: String? = nil,
        extraSettings: [String: String]? = nil
    ) {
        self.salonAddress = salonAddress
        self.timezoneIdentifier = timezoneIdentifier
        self.floorPresetMode = floorPresetMode
        self.uiTheme = uiTheme
        self.seasonalTheme = seasonalTheme
        self.uniformMode = uniformMode
        self.uniformColorHex = uniformColorHex
        self.floorTileStyle = floorTileStyle
        self.wallSlatStyle = wallSlatStyle
        self.ongDiaAltarStyle = ongDiaAltarStyle
        self.waterFountainStyle = waterFountainStyle
        self.appointmentReductionPct = appointmentReductionPct
        self.bellChimeEnabled = bellChimeEnabled
        self.rosterDensity = rosterDensity
        self.extraSettings = extraSettings
    }
}

/// Portable snapshot of a historical `ShiftSessionRecord`.
public struct BackupShiftSession: Codable, Equatable, Sendable {
    public var id: String
    public var shiftDate: String
    public var status: String
    public var openedAtMs: Int64
    public var closedAtMs: Int64?

    public init(id: String, shiftDate: String, status: String, openedAtMs: Int64, closedAtMs: Int64? = nil) {
        self.id = id
        self.shiftDate = shiftDate
        self.status = status
        self.openedAtMs = openedAtMs
        self.closedAtMs = closedAtMs
    }
}

/// Portable snapshot of a `StructuredEventRecord` across active and historical shifts.
public struct BackupStructuredEvent: Codable, Equatable, Sendable {
    public var id: String
    public var shiftSessionId: String
    public var eventType: String
    public var payloadJson: String
    public var occurredAtMs: Int64

    public init(id: String, shiftSessionId: String, eventType: String, payloadJson: String, occurredAtMs: Int64) {
        self.id = id
        self.shiftSessionId = shiftSessionId
        self.eventType = eventType
        self.payloadJson = payloadJson
        self.occurredAtMs = occurredAtMs
    }
}

/// Category (A) portable salon backup payload encrypted inside `.fairqbackup` archives
/// and CloudKit/Drive AppData payloads.
/// Optional extended fields (`salonSettings`, `catalogServices`, `historicalShifts`,
/// `historicalServices`, `structuredEvents`) preserve full salon fidelity while remaining
/// 100% backward-compatible with v1 `.fairqbackup` archives.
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
    public var salonSettings: BackupSalonSettings?
    public var catalogServices: [CatalogServiceOption]?
    public var historicalShifts: [BackupShiftSession]?
    public var historicalServices: [QueueServiceItem]?
    public var structuredEvents: [BackupStructuredEvent]?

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
        pinHashesByTechId: [String: String]? = nil,
        salonSettings: BackupSalonSettings? = nil,
        catalogServices: [CatalogServiceOption]? = nil,
        historicalShifts: [BackupShiftSession]? = nil,
        historicalServices: [QueueServiceItem]? = nil,
        structuredEvents: [BackupStructuredEvent]? = nil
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
        self.salonSettings = salonSettings
        self.catalogServices = catalogServices
        self.historicalShifts = historicalShifts
        self.historicalServices = historicalServices
        self.structuredEvents = structuredEvents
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
        guard let schemaVer = UInt16(exactly: payload.schemaVersion),
              schemaVer >= 1,
              schemaVer <= BackupArchiveHeader.currentSchemaVersion else {
            throw CryptoEngineError.unsupportedSchemaVersion(UInt16(clamping: max(0, payload.schemaVersion)))
        }
        let jsonData = try JSONEncoder().encode(payload)
        return try CryptoEngine.encryptBackup(
            plaintext: jsonData,
            secret: password,
            keyMode: .password,
            schemaVersion: schemaVer,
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
        guard let payloadVersion = UInt16(exactly: payload.schemaVersion),
              payloadVersion == decrypted.header.schemaVersion else {
            throw CryptoEngineError.unsupportedSchemaVersion(decrypted.header.schemaVersion)
        }
        return (decrypted.header, payload)
    }

    public static func sanitizedFilename(salonName: String, dateString: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleanedName = salonName.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let stem = String(cleanedName).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        let finalStem = stem.isEmpty ? "FairQSalon" : stem

        let cleanedDate = dateString.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let dateStem = String(cleanedDate).trimmingCharacters(in: CharacterSet(charactersIn: "-_"))
        let finalDate = dateStem.isEmpty ? "backup" : dateStem
        return "\(finalStem)_\(finalDate).fairqbackup"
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
        guard fileManager.fileExists(atPath: dir.path) else { return }
        do {
            try fileManager.removeItem(at: dir)
        } catch {
            NSLog("[FairQ Backup] Failed to clean staged backup files: %@", error.localizedDescription)
        }
    }
}
