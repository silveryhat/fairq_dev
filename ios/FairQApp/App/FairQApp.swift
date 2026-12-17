import SwiftUI

@main
struct FairQApp: App {
    @StateObject private var localization = LocalizationManager()
    @StateObject private var liveQueueViewModel = LiveQueueViewModel()
    private let databaseManager: DatabaseManager?

    init() {
        self.databaseManager = try? PersistenceBootstrap.launch(keychainStore: KeychainStore()).databaseManager
    }

    var body: some Scene {
        WindowGroup {
            LiveQueueScreen(viewModel: liveQueueViewModel)
                .environmentObject(localization)
        }
    }
}
