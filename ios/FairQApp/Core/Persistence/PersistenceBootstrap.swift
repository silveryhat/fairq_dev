import Foundation

/// Coordinates launch-time persistence initialization, including the Clean Install Orphan Purge
/// when no local SQLite salon database exists (e.g., iOS uninstall/reinstall with persisted Keychain).
public enum PersistenceBootstrap {
    public struct Result: @unchecked Sendable {
        public let databaseManager: DatabaseManager
        public let didRunOrphanPurge: Bool
    }

    public static func launch(
        directoryURL: URL? = nil,
        keychainStore: KeychainStoring = KeychainStore(),
        fileManager: FileManager = .default
    ) throws -> Result {
        let resolvedDir = try directoryURL ?? DatabaseManager.defaultDirectoryURL(fileManager: fileManager)
        let dbFileURL = resolvedDir.appendingPathComponent(DatabaseManager.databaseFileName)
        let databaseExists = fileManager.fileExists(atPath: dbFileURL.path)

        var didPurge = false
        if !databaseExists {
            try keychainStore.performCleanInstallOrphanPurge()
            didPurge = true
        }

        let dbManager = try DatabaseManager(directoryURL: resolvedDir, fileManager: fileManager)
        return Result(databaseManager: dbManager, didRunOrphanPurge: didPurge)
    }
}
