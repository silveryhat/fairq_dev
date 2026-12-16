import SwiftUI

@main
struct FairQApp: App {
    @StateObject private var localization = LocalizationManager()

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
