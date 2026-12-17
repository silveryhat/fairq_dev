import Foundation

/// Enforces the 15-second inactivity timeout on PIN / Passcode / Recovery Key verification prompts,
/// resetting on user activity and pausing while OS biometric sheets are active.
public final class InactivityTimerController: @unchecked Sendable {
    public static let defaultTimeoutSeconds: TimeInterval = 15.0

    public let timeoutSeconds: TimeInterval
    private let queue: DispatchQueue
    private var timer: DispatchSourceTimer?
    private var isPausedForBiometrics: Bool = false
    private var isActive: Bool = false
    private var onTimeout: (() -> Void)?

    public init(
        timeoutSeconds: TimeInterval = defaultTimeoutSeconds,
        queue: DispatchQueue = .main
    ) {
        self.timeoutSeconds = timeoutSeconds
        self.queue = queue
    }

    deinit {
        cancel()
    }

    public func start(onTimeout: @escaping () -> Void) {
        self.onTimeout = onTimeout
        self.isActive = true
        self.isPausedForBiometrics = false
        scheduleTimer()
    }

    /// Resets the countdown on any keystroke or tap.
    public func recordActivity() {
        guard isActive, !isPausedForBiometrics else { return }
        scheduleTimer()
    }

    /// Pauses the inactivity timer while an OS biometric sheet (Face ID / Touch ID) is presented.
    public func pauseForBiometricSheet() {
        guard isActive else { return }
        isPausedForBiometrics = true
        cancelTimerOnly()
    }

    /// Resumes the inactivity timer after an OS biometric sheet dismisses.
    public func resumeAfterBiometricSheet() {
        guard isActive, isPausedForBiometrics else { return }
        isPausedForBiometrics = false
        scheduleTimer()
    }

    public func cancel() {
        isActive = false
        isPausedForBiometrics = false
        onTimeout = nil
        cancelTimerOnly()
    }

    private func scheduleTimer() {
        cancelTimerOnly()
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + timeoutSeconds)
        source.setEventHandler { [weak self] in
            guard let self, self.isActive, !self.isPausedForBiometrics else { return }
            let callback = self.onTimeout
            self.cancel()
            callback?()
        }
        self.timer = source
        source.resume()
    }

    private func cancelTimerOnly() {
        timer?.setEventHandler {}
        timer?.cancel()
        timer = nil
    }
}
