import SwiftUI

@main
struct FairQApp: App {
    @StateObject private var localization = LocalizationManager()
    private let keychainStore = KeychainStore()
    private let databaseManager: DatabaseManager?

    init() {
        self.databaseManager = try? PersistenceBootstrap.launch(keychainStore: KeychainStore()).databaseManager
    }

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Text(localization.string(for: "app.name"))
                    .font(.title2.bold())
                Text(localization.string(for: "onboarding.quick_start.subtitle"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding()
            .environmentObject(localization)
        }
    }
}
