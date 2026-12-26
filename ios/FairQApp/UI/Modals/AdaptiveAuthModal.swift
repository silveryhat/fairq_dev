import AudioToolbox
import SwiftUI
import UIKit

/// Adaptive PIN / Passcode / Biometrics / Local Recovery Key Modal enforcing Section 3:
/// - Large Numeric Keypad for 4-digit Tech PIN & 6-digit Owner PIN
/// - Full keyboard (autocorrect/autocap/smart-punctuation disabled + eye reveal toggle) for Passcode & Recovery Key
/// - Dual-PIN toggle (Tech PIN <-> Owner Auth + Biometrics if eligible)
/// - 15-second `InactivityTimerController` (resets on tap/keystroke, pauses during OS biometric sheet)
public struct AdaptiveAuthModalView: View {
    public let request: AdaptiveAuthRequest
    public let authService: AuthService
    public let onDismiss: () -> Void

    @EnvironmentObject private var localization: LocalizationManager
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var useRecoveryKeyMode: Bool = false
    @State private var isSettingNewOwnerCredential: Bool = false
    @State private var newOwnerCredential: String = ""
    @State private var confirmNewOwnerCredential: String = ""
    @State private var inputText: String = ""
    @State private var revealSecret: Bool = false
    @State private var errorMessage: String?
    @State private var biometricsAvailable: Bool = false
    @State private var biometricTask: Task<Void, Never>?
    @StateObject private var timerController = InactivityTimerController(timeoutSeconds: InactivityTimerController.defaultTimeoutSeconds)

    public init(request: AdaptiveAuthRequest, authService: AuthService, onDismiss: @escaping () -> Void) {
        self.request = request
        self.authService = authService
        self.onDismiss = onDismiss
    }

    private var activeOwnerMode: OwnerAuthMode? {
        if case .ownerOnly(let mode, _) = request.mode { return mode }
        return nil
    }

    private var activePromptContext: AuthPromptContext? {
        if case .ownerOnly(_, let ctx) = request.mode { return ctx }
        return nil
    }

    private var usesNumericKeypad: Bool {
        if isSettingNewOwnerCredential || useRecoveryKeyMode { return false }
        if let ownerMode = activeOwnerMode {
            return ownerMode == .pin6
        }
        return true // 4-digit Tech PIN
    }

    private var targetOwnerRecoveryMode: OwnerAuthMode {
        activeOwnerMode ?? .pin6
    }

    private var targetPinLength: Int {
        activeOwnerMode == .pin6 ? 6 : 4
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Persistent Header matching Salon Settings
            HStack {
                Text(request.title)
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                Button {
                    timerController.cancel()
                    onDismiss()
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

            Divider().background(FairQTheme.borderWarm)

            if usesNumericKeypad {
                GeometryReader { geo in
                    VStack(spacing: 14) {
                        if let errorMessage {
                            Text(errorMessage)
                                .font(.caption.bold())
                                .foregroundColor(.red)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }

                        FairQPinDotsView(count: inputText.count, length: targetPinLength, reduceMotion: reduceMotion)

                        FairQNumericKeypad(reduceMotion: reduceMotion, onKeyTap: handleKeyTap)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if let ctx = activePromptContext, ctx.allowsBiometrics, biometricsAvailable {
                            Button {
                                triggerBiometrics(context: ctx)
                            } label: {
                                Label(localization.string(for: "auth.use_biometrics"), systemImage: "faceid")
                                    .font(.subheadline.bold())
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .padding(.top, 2)
                            }
                            .buttonStyle(.plain)
                        }

                        if activeOwnerMode != nil {
                            Button {
                                useRecoveryKeyMode = true
                                inputText = ""
                                errorMessage = nil
                                timerController.recordActivity()
                            } label: {
                                Text(localization.string(for: "auth.forgot_pin"))
                                    .font(.caption.bold())
                                    .foregroundColor(FairQTheme.espressoSecondary)
                                    .padding(.top, 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .frame(width: geo.size.width * 0.95, height: geo.size.height * 0.95)
                    .background(FairQTheme.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.03), radius: 6, y: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .background(FairQTheme.ivoryBackground)
            } else {
                ScrollView {
                    VStack(spacing: 18) {
                        VStack(spacing: 16) {
                            if isSettingNewOwnerCredential {
                                setNewOwnerCredentialView
                            } else {
                                if let errorMessage {
                                    Text(errorMessage)
                                        .font(.caption.bold())
                                        .foregroundColor(.red)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal)
                                }

                                fullKeyboardCredentialView

                                if let ctx = activePromptContext, ctx.allowsBiometrics, biometricsAvailable {
                                    Button {
                                        triggerBiometrics(context: ctx)
                                    } label: {
                                        Label(localization.string(for: "auth.use_biometrics"), systemImage: "faceid")
                                            .font(.subheadline.bold())
                                            .foregroundColor(FairQTheme.sageTeal)
                                            .padding(.top, 4)
                                    }
                                    .buttonStyle(.plain)
                                }

                                if activeOwnerMode != nil {
                                    Button {
                                        useRecoveryKeyMode.toggle()
                                        inputText = ""
                                        errorMessage = nil
                                        timerController.recordActivity()
                                    } label: {
                                        Text(
                                            useRecoveryKeyMode
                                                ? localization.string(for: "auth.back_to_credential")
                                                : localization.string(for: "auth.forgot_pin")
                                        )
                                        .font(.caption.bold())
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                        .padding(.top, 2)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: 420)
                        .background(FairQTheme.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.03), radius: 6, y: 2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(18)
                }
                .background(FairQTheme.ivoryBackground)
            }
        }
        .preferredColorScheme(themeManager.currentTheme.isDark ? .dark : .light)
        .fairQAutoDismissKeyboard()
        .onAppear {
            biometricsAvailable = authService.isBiometricsEnabled()
            timerController.start {
                onDismiss()
            }
        }
        .onDisappear {
            biometricTask?.cancel()
            biometricTask = nil
            timerController.cancel()
        }
    }

    private var setNewOwnerCredentialView: some View {
        let mode = targetOwnerRecoveryMode
        let placeholder = localization.string(for: mode == .pin6 ? "auth.new_pin.placeholder" : "auth.new_passcode.placeholder")
        let confirmPlaceholder = localization.string(for: mode == .pin6 ? "auth.confirm_pin.placeholder" : "auth.confirm_passcode.placeholder")
        let isValid = AuthService.validateOwnerCredential(newOwnerCredential, mode: mode)
            && newOwnerCredential == confirmNewOwnerCredential

        return VStack(spacing: 14) {
            Text(localization.string(for: mode == .pin6 ? "auth.new_pin.title" : "auth.new_passcode.title"))
                .font(.headline)
                .foregroundColor(FairQTheme.espresso)
                .multilineTextAlignment(.center)

            Text(localization.string(for: "auth.recovery.verified_subtitle"))
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)
                .multilineTextAlignment(.center)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption.bold())
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
            }

            HStack {
                Group {
                    if revealSecret {
                        TextField(placeholder, text: $newOwnerCredential)
                    } else {
                        SecureField(placeholder, text: $newOwnerCredential)
                    }
                }
                .keyboardType(mode == .pin6 ? .numberPad : .asciiCapable)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .onChange(of: newOwnerCredential) { val in
                    if mode == .pin6 {
                        let digits = String(val.filter(\.isNumber).prefix(6))
                        if digits != val { newOwnerCredential = digits }
                    }
                    errorMessage = nil
                    timerController.recordActivity()
                }

                Button {
                    revealSecret.toggle()
                    timerController.recordActivity()
                } label: {
                    Image(systemName: revealSecret ? "eye.slash" : "eye")
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .frame(minWidth: 40, minHeight: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("fairq.keepKeyboardOnTap")
                .accessibilityLabel(revealSecret ? "Hide password" : "Show password")
            }
            .padding(12)
            .background(FairQTheme.chromeSurface)
            .cornerRadius(10)

            Group {
                if revealSecret {
                    TextField(confirmPlaceholder, text: $confirmNewOwnerCredential)
                } else {
                    SecureField(confirmPlaceholder, text: $confirmNewOwnerCredential)
                }
            }
            .keyboardType(mode == .pin6 ? .numberPad : .asciiCapable)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .onChange(of: confirmNewOwnerCredential) { val in
                if mode == .pin6 {
                    let digits = String(val.filter(\.isNumber).prefix(6))
                    if digits != val { confirmNewOwnerCredential = digits }
                }
                errorMessage = nil
                timerController.recordActivity()
            }
            .onSubmit {
                if isValid { saveRecoveredOwnerCredential() }
            }
            .padding(12)
            .background(FairQTheme.chromeSurface)
            .cornerRadius(10)

            Button {
                saveRecoveredOwnerCredential()
            } label: {
                Text(localization.string(for: "common.save"))
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isValid ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                    .cornerRadius(12)
            }
            .disabled(!isValid)
        }
    }

    private var fullKeyboardCredentialView: some View {
        let canVerify = !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let fieldPlaceholder = useRecoveryKeyMode ? "XXXX-XXXX-..." : localization.string(for: "auth.passcode.placeholder")
        return VStack(spacing: 12) {
            HStack {
                Group {
                    if revealSecret {
                        TextField(fieldPlaceholder, text: $inputText)
                    } else {
                        SecureField(fieldPlaceholder, text: $inputText)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .onChange(of: inputText) { _ in timerController.recordActivity() }
                .onSubmit {
                    if canVerify { submitCredential() }
                }

                Button {
                    revealSecret.toggle()
                    timerController.recordActivity()
                } label: {
                    Image(systemName: revealSecret ? "eye.slash" : "eye")
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .frame(minWidth: 40, minHeight: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("fairq.keepKeyboardOnTap")
                .accessibilityLabel(revealSecret ? "Hide password" : "Show password")
            }
            .padding(12)
            .background(FairQTheme.chromeSurface)
            .cornerRadius(10)
            .padding(.horizontal)

            Button {
                submitCredential()
            } label: {
                Text(localization.string(for: "auth.verify"))
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(canVerify ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                    .cornerRadius(12)
            }
            .disabled(!canVerify)
            .padding(.horizontal)
        }
    }

    private func handleKeyTap(_ key: String) {
        FairQKeypadFeedback.keyTap(key: key)
        timerController.recordActivity()
        errorMessage = nil
        switch key {
        case "C":
            inputText = ""
        case "⌫":
            if !inputText.isEmpty { inputText.removeLast() }
        default:
            if inputText.count < targetPinLength {
                inputText.append(key)
                if inputText.count == targetPinLength {
                    submitCredential()
                }
            }
        }
    }

    private func submitCredential() {
        timerController.recordActivity()
        do {
            let result: AuthResult
            if useRecoveryKeyMode {
                result = try authService.verifyLocalRecoveryKey(inputText, mode: .standard)
            } else if activeOwnerMode != nil {
                result = try authService.verifyOwnerCredential(inputText)
            } else {
                switch request.mode {
                case .techPinOnly(let techId, _, let hash):
                    result = authService.verifyTechPin(techId: techId, pin: inputText, storedHash: hash)
                case .ownerOnly:
                    result = try authService.verifyOwnerCredential(inputText)
                }
            }

            switch result {
            case .authenticated, .recoveryVerifiedRestoreOverwriteBypass:
                FairQKeypadFeedback.success()
                timerController.cancel()
                onDismiss()
                request.onAuthorized()
            case .recoveryVerifiedRequiresNewCredential:
                FairQKeypadFeedback.success()
                inputText = ""
                newOwnerCredential = ""
                confirmNewOwnerCredential = ""
                errorMessage = nil
                isSettingNewOwnerCredential = true
                timerController.recordActivity()
            case .invalidCredential(let remaining):
                FairQKeypadFeedback.error()
                inputText = ""
                errorMessage = localization.string(for: "auth.error.incorrect_attempts", params: ["remaining": "\(remaining)"])
            case .lockedOut(let seconds):
                FairQKeypadFeedback.error()
                inputText = ""
                errorMessage = localization.string(for: "auth.lockout.message", params: ["seconds": "\(Int(ceil(seconds)))"])
            default:
                FairQKeypadFeedback.error()
                errorMessage = localization.string(for: "auth.error.failed")
            }
        } catch {
            FairQKeypadFeedback.error()
            errorMessage = localization.string(for: "auth.error.generic")
        }
    }

    private func saveRecoveredOwnerCredential() {
        timerController.recordActivity()
        let mode = targetOwnerRecoveryMode
        guard AuthService.validateOwnerCredential(newOwnerCredential, mode: mode) else {
            FairQKeypadFeedback.error()
            errorMessage = localization.string(for: mode == .pin6 ? "auth.error.invalid_pin6" : "auth.error.invalid_passcode")
            return
        }
        guard newOwnerCredential == confirmNewOwnerCredential else {
            FairQKeypadFeedback.error()
            errorMessage = localization.string(for: "auth.error.mismatch")
            return
        }
        do {
            try authService.setOwnerCredential(newOwnerCredential, mode: mode)
            FairQKeypadFeedback.success()
            timerController.cancel()
            onDismiss()
            request.onAuthorized()
        } catch {
            FairQKeypadFeedback.error()
            errorMessage = localization.string(for: "auth.error.save_failed")
        }
    }

    private func triggerBiometrics(context: AuthPromptContext) {
        timerController.pauseForBiometricSheet()
        biometricTask?.cancel()
        biometricTask = Task {
            do {
                let res = try await authService.authenticateOwnerWithBiometrics(context: context, reason: request.title)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    timerController.resumeAfterBiometricSheet()
                    if res == .authenticated {
                        FairQKeypadFeedback.success()
                        timerController.cancel()
                        onDismiss()
                        request.onAuthorized()
                    } else if res == .biometricsInvalidatedFallbackToCredential {
                        biometricsAvailable = false
                        errorMessage = localization.string(for: "auth.error.biometrics_changed")
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    timerController.resumeAfterBiometricSheet()
                    errorMessage = localization.string(for: "auth.error.biometrics_failed")
                }
            }
        }
    }
}

public struct FairQPinDotsView: View {
    public let count: Int
    public let length: Int
    public let reduceMotion: Bool

    public init(count: Int, length: Int, reduceMotion: Bool) {
        self.count = count
        self.length = length
        self.reduceMotion = reduceMotion
    }

    public var body: some View {
        HStack(spacing: 14) {
            ForEach(0..<length, id: \.self) { idx in
                let isFilled = idx < count
                Circle()
                    .fill(isFilled ? FairQTheme.espresso : Color.clear)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(FairQTheme.espresso, lineWidth: 1.5))
                    .scaleEffect(reduceMotion ? 1.0 : (isFilled ? 1.12 : 1.0))
                    .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.65), value: isFilled)
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) of \(length) digits entered")
    }
}

public struct FairQNumericKeypad: View {
    public let reduceMotion: Bool
    public let onKeyTap: (String) -> Void

    public init(reduceMotion: Bool, onKeyTap: @escaping (String) -> Void) {
        self.reduceMotion = reduceMotion
        self.onKeyTap = onKeyTap
    }

    public var body: some View {
        let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["C", "0", "⌫"]]
        VStack(spacing: 12) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 18) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            onKeyTap(key)
                        } label: {
                            Text(key)
                                .font(.title.bold())
                                .foregroundColor(FairQTheme.espresso)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .frame(minHeight: 52)
                        }
                        .buttonStyle(NumericKeypadButtonStyle(reduceMotion: reduceMotion))
                        .accessibilityLabel(key == "C" ? "Clear" : (key == "⌫" ? "Delete" : key))
                    }
                }
            }
        }
        .onAppear {
            FairQKeypadFeedback.prepare()
        }
    }
}

/// Shared tactile + audio feedback for the numeric keypad:
/// - Pre-warms `UIImpactFeedbackGenerator` & `UINotificationFeedbackGenerator` for zero-lag iPhone haptics.
/// - Plays standard iOS keyboard click (`1104`) on devices without a Taptic Engine (e.g., iPad).
@MainActor
public enum FairQKeypadFeedback {
    private static let digitImpact = UIImpactFeedbackGenerator(style: .medium)
    private static let actionImpact = UIImpactFeedbackGenerator(style: .light)
    private static let notification = UINotificationFeedbackGenerator()

    public static func prepare() {
        digitImpact.prepare()
        actionImpact.prepare()
        notification.prepare()
    }

    public static func keyTap(key: String) {
        if key == "C" || key == "⌫" {
            actionImpact.impactOccurred()
            actionImpact.prepare()
        } else {
            digitImpact.impactOccurred()
            digitImpact.prepare()
        }
        if UIDevice.current.userInterfaceIdiom == .pad {
            AudioServicesPlaySystemSound(1104)
        }
    }

    public static func buttonTap() {
        digitImpact.impactOccurred()
        digitImpact.prepare()
        if UIDevice.current.userInterfaceIdiom == .pad {
            AudioServicesPlaySystemSound(1104)
        }
    }

    public static func success() {
        notification.notificationOccurred(.success)
        notification.prepare()
    }

    public static func error() {
        notification.notificationOccurred(.error)
        notification.prepare()
    }
}

private struct NumericKeypadButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(configuration.isPressed ? FairQTheme.sageTeal.opacity(0.42) : FairQTheme.chromeSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        configuration.isPressed ? FairQTheme.sageTeal : FairQTheme.borderWarm.opacity(0.65),
                        lineWidth: configuration.isPressed ? 2.4 : 1
                    )
            )
            .shadow(
                color: configuration.isPressed ? FairQTheme.sageTeal.opacity(0.55) : .clear,
                radius: configuration.isPressed ? 12 : 0,
                x: 0,
                y: 0
            )
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? 0.94 : 1.0))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
