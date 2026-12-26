import SwiftUI
import UIKit

/// Standalone First-Launch Quick Salon Setup Wizard (Section 5D):
/// - Presented in the same 75% × 85% blurred modal style as Salon Settings.
/// - Configures valid single-line Salon Name, App Language, Timezone, Initial Defaults,
///   and Salon Credentials (Owner 6-Digit Master PIN + PIN Recovery Passkey) with single photo-confirmation checkbox.
public struct QuickSetupWizardView: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    public var onCompleted: (SalonConfigRecord) -> Void

    private enum SetupField: Hashable {
        case salonName
        case ownerPin
    }

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var focusedField: SetupField?
    @State private var salonName: String = ""
    @State private var timezoneId: String = TimeZone.current.identifier
    @State private var ownerPin6: String = Self.generateRandomPin6()
    @State private var recoveryKey: String? = try? CryptoEngine.generateLocalRecoveryKey()
    @State private var confirmedCredentialsSaved: Bool = false
    @State private var activeSectionId: String? = "setup.salon"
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
        recoveryKey != nil &&
        confirmedCredentialsSaved &&
        !isSubmitting
    }

    public var body: some View {
        GeometryReader { geo in
            let modalSize = FairQModalLayout.overlaySize(
                for: geo.size,
                horizontalSizeClass: horizontalSizeClass,
                verticalSizeClass: verticalSizeClass
            )
            let modalWidth = modalSize.width
            let modalHeight = modalSize.height

            ZStack {
                LiveQueueScreen(viewModel: coordinator.sandboxViewModel)
                    .allowsHitTesting(false)
                    .blur(radius: 10)

                Color.black.opacity(0.28)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Persistent Header matching Salon Settings
                    HStack {
                        Text(localization.string(for: "setup.title"))
                            .font(.headline)
                            .foregroundColor(FairQTheme.espresso)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Button {
                            dismissKeyboard()
                            coordinator.route = .quickStartOverSandbox
                        } label: {
                            Text(localization.string(for: "common.cancel"))
                                .font(.subheadline.bold())
                                .foregroundColor(FairQTheme.espresso)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(FairQTheme.chromeSurface)
                                .cornerRadius(9)
                                .frame(minWidth: 44, minHeight: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(FairQTheme.cardSurface)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        dismissKeyboard()
                    }

                    Divider().background(FairQTheme.borderWarm)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            // 1. Salon Name, Language & Timezone
                            SalonSettingsSectionCard(
                                id: "setup.salon",
                                title: localization.string(for: "setup.salon_name.label"),
                                activeSection: $activeSectionId
                            ) {
                                VStack(alignment: .leading, spacing: 14) {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(localization.string(for: "setup.salon_name.label"))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(FairQTheme.espresso)
                                        Text(localization.string(for: "setup.salon_name.desc"))
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        TextField(localization.string(for: "setup.salon_name.placeholder"), text: $salonName)
                                            .font(.system(size: 20, weight: .medium, design: .serif))
                                            .foregroundColor(FairQTheme.espresso)
                                            .focused($focusedField, equals: .salonName)
                                            .submitLabel(.done)
                                            .onSubmit {
                                                dismissKeyboard()
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .background(FairQTheme.ivoryBackground)
                                            .cornerRadius(9)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                            )
                                    }

                                    Divider()

                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(localization.string(for: "setup.language.label"))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(FairQTheme.espresso)
                                        Text(localization.string(for: "setup.language.desc"))
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        FairQSegmentedControl(
                                            selection: Binding(
                                                get: { localization.language },
                                                set: { newLang in
                                                    localization.setLanguage(newLang)
                                                }
                                            ),
                                            options: [
                                                (AppLanguage.en, "English"),
                                                (AppLanguage.vi, "Tiếng Việt")
                                            ],
                                            onSelect: {
                                                dismissKeyboard()
                                                activeSectionId = "setup.salon"
                                            }
                                        )
                                    }

                                    Divider()

                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(localization.string(for: "setup.timezone.label"))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(FairQTheme.espresso)
                                        Text(localization.string(for: "setup.timezone.desc"))
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Picker(localization.string(for: "setup.timezone.label"), selection: $timezoneId) {
                                            ForEach(FairQTimeZones.americaAndCanadaIdentifiers(including: timezoneId), id: \.self) { tz in
                                                Text(tz).tag(tz)
                                            }
                                        }
                                        .pickerStyle(.menu)
                                        .tint(FairQTheme.sageTeal)
                                        .onChange(of: timezoneId) { _ in
                                            dismissKeyboard()
                                            activeSectionId = "setup.salon"
                                        }
                                        .simultaneousGesture(
                                            TapGesture().onEnded {
                                                dismissKeyboard()
                                                activeSectionId = "setup.salon"
                                            }
                                        )
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(FairQTheme.ivoryBackground)
                                        .cornerRadius(9)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                        )
                                    }
                                }
                            }

                            // 2. Initial Defaults (directly under Salon Name)
                            SalonSettingsSectionCard(
                                id: "setup.defaults",
                                title: localization.string(for: "setup.defaults.title"),
                                activeSection: $activeSectionId
                            ) {
                                Text(localization.string(for: "setup.defaults.body"))
                                    .font(.subheadline)
                                    .foregroundColor(FairQTheme.espressoSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .simultaneousGesture(
                                TapGesture().onEnded {
                                    dismissKeyboard()
                                }
                            )

                            // 3. Salon Credentials (Merged Owner 6-Digit Master PIN + PIN Recovery Passkey)
                            SalonSettingsSectionCard(
                                id: "setup.credentials",
                                title: localization.string(for: "setup.credentials.title"),
                                activeSection: $activeSectionId
                            ) {
                                VStack(alignment: .leading, spacing: 14) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(localization.string(for: "setup.owner_pin.title"))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(FairQTheme.espresso)
                                        Text(localization.string(for: "setup.owner_pin.desc"))
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                            .fixedSize(horizontal: false, vertical: true)

                                        HStack(spacing: 10) {
                                            Pin6UITextField(
                                                placeholder: localization.string(for: "setup.owner_pin.placeholder"),
                                                text: $ownerPin6,
                                                onFocusChanged: { isFocused in
                                                    if isFocused {
                                                        focusedField = .ownerPin
                                                    } else if focusedField == .ownerPin {
                                                        focusedField = nil
                                                    }
                                                }
                                            )
                                            .onChange(of: ownerPin6) { _ in
                                                confirmedCredentialsSaved = false
                                            }
                                            .padding(.horizontal, 12)
                                            .frame(maxWidth: .infinity, minHeight: 62, maxHeight: 62)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .fill(FairQTheme.upNextGoldBg.opacity(0.45))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 1.5)
                                            )
                                            .shadow(color: FairQTheme.highlightGlow.opacity(0.55), radius: 10, x: 0, y: 0)

                                            Button {
                                                dismissKeyboard()
                                                activeSectionId = "setup.credentials"
                                                ownerPin6 = Self.generateRandomPin6()
                                                confirmedCredentialsSaved = false
                                            } label: {
                                                VStack(spacing: 3) {
                                                    Image(systemName: "arrow.clockwise")
                                                        .font(.subheadline.bold())
                                                    Text(localization.string(for: "setup.owner_pin.regenerate"))
                                                        .font(.caption2.bold())
                                                        .lineLimit(1)
                                                        .minimumScaleFactor(0.6)
                                                }
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 4)
                                                .frame(width: max(68, modalWidth * 0.10), height: 62)
                                                .background(FairQTheme.sageTeal)
                                                .cornerRadius(12)
                                                .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }

                                    Divider()

                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(localization.string(for: "setup.recovery_key.title"))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(FairQTheme.espresso)
                                        Text(localization.string(for: "setup.recovery_key.desc"))
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                            .fixedSize(horizontal: false, vertical: true)

                                        if let recoveryKey {
                                            Text(recoveryKey)
                                                .font(.system(.title3, design: .monospaced).bold())
                                                .foregroundColor(FairQTheme.espresso)
                                                .multilineTextAlignment(.center)
                                                .lineLimit(2)
                                                .minimumScaleFactor(0.75)
                                                .fixedSize(horizontal: false, vertical: true)
                                                .textSelection(.enabled)
                                                .padding(.vertical, 14)
                                                .padding(.horizontal, 12)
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
                                        } else {
                                            VStack(spacing: 8) {
                                                Text(localization.string(for: "setup.recovery_key.error_generate"))
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundColor(.red)
                                                    .multilineTextAlignment(.center)
                                                Button {
                                                    recoveryKey = try? CryptoEngine.generateLocalRecoveryKey()
                                                    confirmedCredentialsSaved = false
                                                } label: {
                                                    Text(localization.string(for: "live_display.modal.retry_wifi"))
                                                        .font(.subheadline.bold())
                                                        .foregroundColor(.white)
                                                        .padding(.horizontal, 16)
                                                        .padding(.vertical, 8)
                                                        .background(FairQTheme.sageTeal)
                                                        .cornerRadius(8)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                            .padding(.vertical, 12)
                                            .frame(maxWidth: .infinity)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        dismissKeyboard()
                                        activeSectionId = "setup.credentials"
                                    }

                                    setupCheckboxRow(
                                        title: localization.string(for: "setup.credentials.confirm"),
                                        isChecked: $confirmedCredentialsSaved
                                    )
                                }
                            }

                            if let errorMessage {
                                Text(errorMessage)
                                    .foregroundColor(.red)
                                    .font(.caption.weight(.semibold))
                            }

                            Button {
                                dismissKeyboard()
                                submit()
                            } label: {
                                HStack {
                                    Spacer()
                                    if isSubmitting {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    } else {
                                        Text(localization.string(for: "setup.finish"))
                                            .font(.headline.bold())
                                            .foregroundColor(.white)
                                    }
                                    Spacer()
                                }
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(canSubmit ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                                .cornerRadius(12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!canSubmit)
                        }
                        .padding(16)
                        .frame(width: modalWidth)
                    }
                    .background(FairQTheme.ivoryBackground)
                    .modifier(InteractiveScrollKeyboardDismissModifier())
                    .onTapGesture {
                        dismissKeyboard()
                    }
                }
                .frame(width: modalWidth, height: modalHeight)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.24), radius: 24, y: 10)
            }
        }
        .onAppear {
            coordinator.sandboxViewModel.isExternallyObscured = true
        }
    }

    private func setupCheckboxRow(title: String, isChecked: Binding<Bool>) -> some View {
        Button {
            dismissKeyboard()
            activeSectionId = "setup.credentials"
            withAnimation(.easeInOut(duration: 0.14)) {
                isChecked.wrappedValue.toggle()
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isChecked.wrappedValue ? "checkmark.square.fill" : "square")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(
                        isChecked.wrappedValue
                            ? Color(red: 52 / 255, green: 168 / 255, blue: 83 / 255)
                            : FairQTheme.espressoSecondary
                    )
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(FairQTheme.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChecked.wrappedValue ? [.isButton, .isSelected] : [.isButton])
    }

    private func submit() {
        guard let validRecoveryKey = recoveryKey else {
            errorMessage = localization.string(for: "setup.recovery_key.error_generate")
            return
        }
        isSubmitting = true
        errorMessage = nil
        let input = QuickSetupInput(
            salonName: salonName,
            appLanguage: localization.language,
            timezoneIdentifier: timezoneId,
            ownerPin6: ownerPin6,
            recoveryKey: validRecoveryKey
        )
        Task {
            do {
                let config = try await coordinator.completeQuickSetup(input)
                onCompleted(config)
            } catch let setupError as QuickSetupError {
                NSLog("[FairQ Setup] Validation failed: %@", String(describing: setupError))
                errorMessage = localization.string(for: "setup.error.invalid_input")
                isSubmitting = false
            } catch {
                NSLog("[FairQ Setup] Persistence/Keychain failed: %@", error.localizedDescription)
                errorMessage = error.localizedDescription
                isSubmitting = false
            }
        }
    }

    private func dismissKeyboard() {
        focusedField = nil
        FairQKeyboardDismiss.dismiss()
    }

    private static func generateRandomPin6() -> String {
        String(format: "%06d", Int.random(in: 0...999_999))
    }
}

private struct InteractiveScrollKeyboardDismissModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollDismissesKeyboard(.interactively)
        } else {
            content
        }
    }
}

/// UIKit-backed 6-digit PIN field that strictly prevents entering or pasting more than 6 numeric digits.
private struct Pin6UITextField: UIViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var onFocusChanged: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UITextField {
        let tf = UITextField()
        tf.delegate = context.coordinator
        tf.keyboardType = .numberPad
        tf.textAlignment = .center
        tf.font = UIFont.monospacedSystemFont(ofSize: 30, weight: .bold)
        tf.adjustsFontSizeToFitWidth = true
        tf.minimumFontSize = 18
        tf.textColor = UIColor(FairQTheme.espresso)
        tf.placeholder = placeholder
        tf.text = text
        tf.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tf.setContentHuggingPriority(.defaultLow, for: .horizontal)
        tf.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        return tf
    }

    @available(iOS 16.0, *)
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        let width = proposal.width ?? uiView.intrinsicContentSize.width
        let height = proposal.height ?? uiView.intrinsicContentSize.height
        return CGSize(width: width, height: height)
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if uiView.text != text {
            uiView.text = text
        }
        uiView.placeholder = placeholder
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: Pin6UITextField

        init(parent: Pin6UITextField) {
            self.parent = parent
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.onFocusChanged(true)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.onFocusChanged(false)
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            if string.isEmpty { return true }
            let digitsOnly = string.filter(\.isNumber)
            guard digitsOnly.count == string.count else { return false }
            let current = textField.text ?? ""
            guard let swiftRange = Range(range, in: current) else { return false }
            let updated = current.replacingCharacters(in: swiftRange, with: digitsOnly)
            return updated.count <= 6
        }

        @objc func editingChanged(_ textField: UITextField) {
            let clamped = String((textField.text ?? "").filter(\.isNumber).prefix(6))
            if textField.text != clamped {
                textField.text = clamped
            }
            if parent.text != clamped {
                parent.text = clamped
            }
        }
    }
}
