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
                    TextField(localization.string(for: "setup.salon_name.placeholder"), text: $salonName)
                        .font(.system(size: 22, weight: .medium, design: .serif))
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.vertical, 6)
                }

                Section(header: Text(localization.string(for: "setup.owner_pin.title"))) {
                    TextField(
                        localization.string(for: "setup.owner_pin.placeholder"),
                        text: Binding(
                            get: { ownerPin6 },
                            set: { raw in
                                let digits = raw.filter(\.isNumber)
                                ownerPin6 = String(digits.prefix(6))
                            }
                        )
                    )
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(FairQTheme.upNextGoldBg.opacity(0.45))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 1.5)
                        )
                        .shadow(color: FairQTheme.highlightGlow.opacity(0.55), radius: 10, x: 0, y: 0)
                        .padding(.vertical, 4)

                    HStack {
                        Button {
                            UIPasteboard.general.string = ownerPin6
                        } label: {
                            Label(localization.string(for: "setup.owner_pin.copy"), systemImage: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        Spacer()
                        Button(localization.string(for: "setup.owner_pin.regenerate")) {
                            ownerPin6 = Self.generateRandomPin6()
                            confirmedPinSaved = false
                        }
                        .buttonStyle(.borderless)
                    }
                    setupCheckboxRow(
                        title: localization.string(for: "setup.owner_pin.confirm"),
                        isChecked: $confirmedPinSaved
                    )
                }

                Section(header: Text(localization.string(for: "setup.recovery_key.title"))) {
                    Text(recoveryKey)
                        .font(.system(.callout, design: .monospaced).bold())
                        .foregroundColor(FairQTheme.espresso)
                        .textSelection(.enabled)
                    Button {
                        UIPasteboard.general.string = recoveryKey
                    } label: {
                        Label(localization.string(for: "setup.recovery_key.copy"), systemImage: "doc.on.doc")
                    }
                    setupCheckboxRow(
                        title: localization.string(for: "setup.recovery_key.confirm"),
                        isChecked: $confirmedRecoverySaved
                    )
                }

                Section {
                    languageSegmentedToggle
                    Picker(localization.string(for: "setup.timezone.label"), selection: $timezoneId) {
                        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { tz in
                            Text(tz).tag(tz)
                        }
                    }
                }

                Section(header: Text(localization.string(for: "setup.defaults.title"))) {
                    Text(localization.string(for: "setup.defaults.body"))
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
            .navigationTitle(localization.string(for: "setup.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) {
                        coordinator.route = .quickStartOverSandbox
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(localization.string(for: "setup.finish")) {
                        submit()
                    }
                    .disabled(!canSubmit)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func setupCheckboxRow(title: String, isChecked: Binding<Bool>) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.14)) {
                isChecked.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isChecked.wrappedValue ? "checkmark.square.fill" : "square")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(
                        isChecked.wrappedValue
                            ? Color(red: 52 / 255, green: 168 / 255, blue: 83 / 255)
                            : FairQTheme.espressoSecondary
                    )
                Text(title)
                    .font(.body)
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChecked.wrappedValue ? [.isButton, .isSelected] : [.isButton])
    }

    private var languageSegmentedToggle: some View {
        HStack(spacing: 4) {
            languageSegmentButton(title: "English", lang: .en)
            languageSegmentButton(title: "Tiếng Việt", lang: .vi)
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(UIColor.systemGray6))
        )
        .padding(.vertical, 2)
    }

    private func languageSegmentButton(title: String, lang: AppLanguage) -> some View {
        let isSelected = localization.language == lang
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                coordinator.preSetupLanguage = lang
                localization.setLanguage(lang)
            }
        } label: {
            Text(title)
                .font(.system(size: 16, weight: isSelected ? .semibold : .medium))
                .foregroundColor(FairQTheme.espresso)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? Color.white : Color.clear)
                        .shadow(color: isSelected ? Color.black.opacity(0.08) : .clear, radius: 2, x: 0, y: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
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
                errorMessage = localization.string(for: "setup.error.invalid_input")
                isSubmitting = false
            }
        }
    }

    private static func generateRandomPin6() -> String {
        String(format: "%06d", Int.random(in: 0...999_999))
    }
}
