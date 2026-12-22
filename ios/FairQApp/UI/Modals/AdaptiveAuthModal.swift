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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var useOwnerMode: Bool = false
    @State private var useRecoveryKeyMode: Bool = false
    @State private var inputText: String = ""
    @State private var revealSecret: Bool = false
    @State private var errorMessage: String?
    @State private var timerController = InactivityTimerController(timeoutSeconds: InactivityTimerController.defaultTimeoutSeconds)

    public init(request: AdaptiveAuthRequest, authService: AuthService, onDismiss: @escaping () -> Void) {
        self.request = request
        self.authService = authService
        self.onDismiss = onDismiss
    }

    private var isDualPin: Bool {
        if case .dualPin = request.mode { return true }
        return false
    }

    private var activeOwnerMode: OwnerAuthMode? {
        switch request.mode {
        case .ownerOnly(let mode, _): return mode
        case .dualPin(_, _, _, let mode, _) where useOwnerMode: return mode
        default: return nil
        }
    }

    private var activePromptContext: AuthPromptContext? {
        switch request.mode {
        case .ownerOnly(_, let ctx): return ctx
        case .dualPin(_, _, _, _, let ctx) where useOwnerMode: return ctx
        default: return nil
        }
    }

    private var usesNumericKeypad: Bool {
        if useRecoveryKeyMode { return false }
        if let ownerMode = activeOwnerMode {
            return ownerMode == .pin6
        }
        return true // 4-digit Tech PIN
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
                        if isDualPin {
                            FairQSegmentedControl(
                                selection: $useOwnerMode,
                                options: [
                                    (false, "Technician PIN"),
                                    (true, "Owner Auth")
                                ],
                                onSelect: {
                                    inputText = ""
                                    useRecoveryKeyMode = false
                                    errorMessage = nil
                                    timerController.recordActivity()
                                }
                            )
                        }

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

                        if let ctx = activePromptContext, ctx.allowsBiometrics, authService.isBiometricsEnabled() {
                            Button {
                                triggerBiometrics(context: ctx)
                            } label: {
                                Label("Use Face ID / Touch ID", systemImage: "faceid")
                                    .font(.subheadline.bold())
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .padding(.top, 2)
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
                                Text(useRecoveryKeyMode ? "Back to Owner PIN / Passcode" : localization.string(for: "auth.forgot_pin"))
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
                            if isDualPin {
                                FairQSegmentedControl(
                                    selection: $useOwnerMode,
                                    options: [
                                        (false, "Technician PIN"),
                                        (true, "Owner Auth")
                                    ],
                                    onSelect: {
                                        inputText = ""
                                        useRecoveryKeyMode = false
                                        errorMessage = nil
                                        timerController.recordActivity()
                                    }
                                )
                            }

                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.caption.bold())
                                    .foregroundColor(.red)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal)
                            }

                            fullKeyboardCredentialView

                            if let ctx = activePromptContext, ctx.allowsBiometrics, authService.isBiometricsEnabled() {
                                Button {
                                    triggerBiometrics(context: ctx)
                                } label: {
                                    Label("Use Face ID / Touch ID", systemImage: "faceid")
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
                                    Text(useRecoveryKeyMode ? "Back to Owner PIN / Passcode" : localization.string(for: "auth.forgot_pin"))
                                        .font(.caption.bold())
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                        .padding(.top, 2)
                                }
                                .buttonStyle(.plain)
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
        .fairQAutoDismissKeyboard()
        .onAppear {
            if case .ownerOnly = request.mode {
                useOwnerMode = true
            }
            timerController.start {
                onDismiss()
            }
        }
        .onDisappear {
            timerController.cancel()
        }
    }

    private var fullKeyboardCredentialView: some View {
        VStack(spacing: 12) {
            HStack {
                Group {
                    if revealSecret {
                        TextField(useRecoveryKeyMode ? "XXXX-XXXX-..." : "Owner Passcode", text: $inputText)
                    } else {
                        SecureField(useRecoveryKeyMode ? "XXXX-XXXX-..." : "Owner Passcode", text: $inputText)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .onChange(of: inputText) { _ in timerController.recordActivity() }

                Button {
                    revealSecret.toggle()
                    timerController.recordActivity()
                } label: {
                    Image(systemName: revealSecret ? "eye.slash" : "eye")
                        .foregroundColor(FairQTheme.espressoSecondary)
                }
            }
            .padding(12)
            .background(FairQTheme.chromeSurface)
            .cornerRadius(10)
            .padding(.horizontal)

            Button {
                submitCredential()
            } label: {
                Text("Verify")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(FairQTheme.sageTeal)
                    .cornerRadius(12)
            }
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
                case .techPinOnly(let techId, _, let hash), .dualPin(let techId, _, let hash, _, _):
                    result = authService.verifyTechPin(techId: techId, pin: inputText, storedHash: hash)
                case .ownerOnly:
                    result = try authService.verifyOwnerCredential(inputText)
                }
            }

            switch result {
            case .authenticated, .recoveryVerifiedRequiresNewCredential, .recoveryVerifiedRestoreOverwriteBypass:
                FairQKeypadFeedback.success()
                timerController.cancel()
                onDismiss()
                request.onAuthorized()
            case .invalidCredential(let remaining):
                FairQKeypadFeedback.error()
                inputText = ""
                errorMessage = "Incorrect credential (\(remaining) attempts left)"
            case .lockedOut(let seconds):
                FairQKeypadFeedback.error()
                inputText = ""
                errorMessage = localization.string(for: "auth.lockout.message", params: ["seconds": "\(Int(ceil(seconds)))"])
            default:
                FairQKeypadFeedback.error()
                errorMessage = "Authentication failed"
            }
        } catch {
            FairQKeypadFeedback.error()
            errorMessage = "Authentication error"
        }
    }

    private func triggerBiometrics(context: AuthPromptContext) {
        timerController.pauseForBiometricSheet()
        Task {
            let res = try? await authService.authenticateOwnerWithBiometrics(context: context, reason: request.title)
            await MainActor.run {
                timerController.resumeAfterBiometricSheet()
                if res == .authenticated {
                    FairQKeypadFeedback.success()
                    timerController.cancel()
                    onDismiss()
                    request.onAuthorized()
                } else if res == .biometricsInvalidatedFallbackToCredential {
                    errorMessage = "Biometrics changed; please enter PIN/Passcode."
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
