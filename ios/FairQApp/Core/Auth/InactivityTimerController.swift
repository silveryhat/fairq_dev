import Combine
import Foundation

/// Enforces the 15-second inactivity timeout on PIN / Passcode / Recovery Key verification prompts,
/// resetting on user activity and pausing while OS biometric sheets are active.
public final class InactivityTimerController: ObservableObject, @unchecked Sendable {
    public static let defaultTimeoutSeconds: TimeInterval = 15.0

    public let timeoutSeconds: TimeInterval
    private let queue: DispatchQueue
    private let lock = NSLock()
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
        lock.lock()
        self.onTimeout = onTimeout
        self.isActive = true
        self.isPausedForBiometrics = false
        scheduleTimerLocked()
        lock.unlock()
    }

    /// Resets the countdown on any keystroke or tap.
    public func recordActivity() {
        lock.lock()
        guard isActive, !isPausedForBiometrics else {
            lock.unlock()
            return
        }
        scheduleTimerLocked()
        lock.unlock()
    }

    /// Pauses the inactivity timer while an OS biometric sheet (Face ID / Touch ID) is presented.
    public func pauseForBiometricSheet() {
        lock.lock()
        guard isActive else {
            lock.unlock()
            return
        }
        isPausedForBiometrics = true
        cancelTimerOnlyLocked()
        lock.unlock()
    }

    /// Resumes the inactivity timer after an OS biometric sheet dismisses.
    public func resumeAfterBiometricSheet() {
        lock.lock()
        guard isActive, isPausedForBiometrics else {
            lock.unlock()
            return
        }
        isPausedForBiometrics = false
        scheduleTimerLocked()
        lock.unlock()
    }

    public func cancel() {
        lock.lock()
        isActive = false
        isPausedForBiometrics = false
        onTimeout = nil
        cancelTimerOnlyLocked()
        lock.unlock()
    }

    private func scheduleTimerLocked() {
        cancelTimerOnlyLocked()
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + timeoutSeconds)
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.lock.lock()
            guard self.isActive, !self.isPausedForBiometrics else {
                self.lock.unlock()
                return
            }
            let callback = self.onTimeout
            self.isActive = false
            self.isPausedForBiometrics = false
            self.onTimeout = nil
            self.cancelTimerOnlyLocked()
            self.lock.unlock()
            callback?()
        }
        self.timer = source
        source.resume()
    }

    private func cancelTimerOnlyLocked() {
        timer?.setEventHandler {}
        timer?.cancel()
        timer = nil
    }
}
