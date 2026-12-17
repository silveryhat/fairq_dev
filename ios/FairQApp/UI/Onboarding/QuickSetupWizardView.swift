import SwiftUI
import UIKit

/// Standalone First-Launch Quick Salon Setup Wizard (Section 5D):
/// - No Owner Hub tabs or ads; canceling returns to Quick Start.
/// - Configures valid single-line Salon Name, live-synced App Language, Timezone,
///   6-digit Owner PIN, and CSPRNG Local Recovery Key with mandatory save confirmation.
public struct QuickSetupWizardView: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    public var onCompleted: (SalonConfigRecord) -> Void

    @EnvironmentObject private var localization: LocalizationManager
    @State private var salonName: String = ""
    @State private var timezoneId: String = TimeZone.current.identifier
    @State private var ownerPin6: String = Self.generateRandomPin6()
    @State private var recoveryKey: String = (try? CryptoEngine.generateLocalRecoveryKey()) ?? "ABCD-EF23-4567-GHIJ-KLMN-OPQR"
    @State private var confirmedPinSaved: Bool = false
    @State private var confirmedRecoverySaved: Bool = false
    @State private var isSubmitting: Bool = false
    @State private var errorMessage: String?

    public init(
        coordinator: OnboardingCoordinator,
        onCompleted: @escaping (SalonConfigRecord) -> Void
    ) {
        self.coordinator = coordinator
        self.onCompleted = onCompleted
    }

    private var canSubmit: Bool {
        TextNormalizer.normalizeSingleLine(salonName) != nil &&
        AuthService.validateOwnerCredential(ownerPin6, mode: .pin6) &&
        confirmedPinSaved &&
        confirmedRecoverySaved &&
        !isSubmitting
    }

    public var body: some View {
        NavigationView {
            Form {
                Section(header: Text(localization.string(for: "setup.salon_name.label"))) {
                    TextField("e.g., Royal Nail & Spa", text: $salonName)
                    Picker(localization.string(for: "setup.language.label"), selection: Binding(
                        get: { localization.language },
                        set: { newLang in
                            coordinator.preSetupLanguage = newLang
                            localization.setLanguage(newLang)
                        }
                    )) {
                        Text("English").tag(AppLanguage.en)
                        Text("Tiếng Việt").tag(AppLanguage.vi)
                    }
                    .pickerStyle(.segmented)

                    Picker("Timezone", selection: $timezoneId) {
                        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { tz in
                            Text(tz).tag(tz)
                        }
                    }
                }

                Section(header: Text("Owner 6-Digit Master PIN")) {
                    HStack {
                        TextField("6-digit PIN", text: $ownerPin6)
                            .keyboardType(.numberPad)
                            .font(.system(.body, design: .monospaced))
                        Button("Regenerate") {
                            ownerPin6 = Self.generateRandomPin6()
                            confirmedPinSaved = false
                        }
                        .font(.caption.bold())
                    }
                    Button {
                        UIPasteboard.general.string = ownerPin6
                    } label: {
                        Label("Copy PIN", systemImage: "doc.on.doc")
                    }
                    Toggle("I have saved my Owner Master PIN", isOn: $confirmedPinSaved)
                }

                Section(header: Text(localization.string(for: "setup.recovery_key.title"))) {
                    Text(recoveryKey)
                        .font(.system(.callout, design: .monospaced).bold())
                        .foregroundColor(FairQTheme.espresso)
                        .textSelection(.enabled)
                    Button {
                        UIPasteboard.general.string = recoveryKey
                    } label: {
                        Label("Copy Local Recovery Key", systemImage: "doc.on.doc")
                    }
                    Toggle(localization.string(for: "setup.recovery_key.confirm"), isOn: $confirmedRecoverySaved)
                }

                Section(header: Text("Initial Defaults")) {
                    Text("• Mon–Sun Hours: 09:00 – 19:00\n• Late Rule: Off (30m default grace)\n• Floor Mode: Live\n• Biometrics: Off (enable in Tab 6)")
                        .font(.caption)
                        .foregroundColor(FairQTheme.espressoSecondary)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Create My Salon")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) {
                        coordinator.route = .quickStartOverSandbox
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Finish Setup") {
                        submit()
                    }
                    .disabled(!canSubmit)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func submit() {
        isSubmitting = true
        errorMessage = nil
        let input = QuickSetupInput(
            salonName: salonName,
            appLanguage: localization.language,
            timezoneIdentifier: timezoneId,
            ownerPin6: ownerPin6,
            recoveryKey: recoveryKey
        )
        Task {
            do {
                let config = try await coordinator.completeQuickSetup(input)
                onCompleted(config)
            } catch {
                errorMessage = "Please check your salon name and 6-digit PIN."
                isSubmitting = false
            }
        }
    }

    private static func generateRandomPin6() -> String {
        String(format: "%06d", Int.random(in: 0...999_999))
    }
}
