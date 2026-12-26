import Foundation

public enum FactoryResetError: Error, Equatable {
    case salonNameMismatch
    case ownerAuthFailed(AuthResult)
}

/// Executes immediate Factory Reset after exact normalized Salon Name + explicit Owner Master PIN/Passcode
/// confirmation (no biometric bypass):
/// - Purges local SQLite DB + Category (A) + Category (B), strictly retaining Category (C).
public final class FactoryResetManager: @unchecked Sendable {
    private let keychain: KeychainStoring

    public init(keychain: KeychainStoring = KeychainStore()) {
        self.keychain = keychain
    }

    public func executeImmediateReset(
        enteredSalonName: String,
        expectedSalonName: String,
        ownerCredential: String,
        authService: AuthService,
        databaseManager: DatabaseManager? = nil,
        databaseDirectoryURL: URL? = nil,
        fileManager: FileManager = .default
    ) throws {
        guard let normEntered = TextNormalizer.normalizeSingleLine(enteredSalonName),
              let normExpected = TextNormalizer.normalizeSingleLine(expectedSalonName),
              normEntered == normExpected else {
            throw FactoryResetError.salonNameMismatch
        }

        let authResult = try authService.verifyOwnerCredential(ownerCredential)
        guard authResult == .authenticated else {
            throw FactoryResetError.ownerAuthFailed(authResult)
        }

        if let databaseManager {
            try databaseManager.closeForFactoryReset(fileManager: fileManager)
        } else {
            let resolvedDir = try databaseDirectoryURL ?? DatabaseManager.defaultDirectoryURL(fileManager: fileManager)
            try DatabaseManager.deleteDatabaseFiles(at: resolvedDir, fileManager: fileManager)
        }
        try keychain.performFactoryResetKeychainWipe()
        OfflineBackupArchiveService.cleanupStagedBackupFiles(fileManager: fileManager)
        BundledFontPDFExporter.cleanupTemporaryPDFs(fileManager: fileManager)
    }

    /// Executes immediate Factory Reset after Owner authentication has already been verified via `AdaptiveAuthModalView`.
    public func executeImmediateResetVerified(
        enteredSalonName: String,
        expectedSalonName: String,
        databaseManager: DatabaseManager? = nil,
        databaseDirectoryURL: URL? = nil,
        fileManager: FileManager = .default
    ) throws {
        guard let normEntered = TextNormalizer.normalizeSingleLine(enteredSalonName),
              let normExpected = TextNormalizer.normalizeSingleLine(expectedSalonName),
              normEntered == normExpected else {
            throw FactoryResetError.salonNameMismatch
        }

        if let databaseManager {
            try databaseManager.closeForFactoryReset(fileManager: fileManager)
        } else {
            let resolvedDir = try databaseDirectoryURL ?? DatabaseManager.defaultDirectoryURL(fileManager: fileManager)
            try DatabaseManager.deleteDatabaseFiles(at: resolvedDir, fileManager: fileManager)
        }
        try keychain.performFactoryResetKeychainWipe()
        OfflineBackupArchiveService.cleanupStagedBackupFiles(fileManager: fileManager)
        BundledFontPDFExporter.cleanupTemporaryPDFs(fileManager: fileManager)
    }
}
