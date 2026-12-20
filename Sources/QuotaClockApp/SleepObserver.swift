import Foundation
import IOKit.pwr_mgt

/// Hears that the Mac is about to sleep, and lets it sleep only once `prepare` is done. macOS waits up to 30 seconds.
@MainActor final class SleepObserver {
    // Macros in IOMessage.h, which Swift does not import.
    private static let canSleep: UInt32 = 0xE000_0270, willSleep: UInt32 = 0xE000_0280, willNotSleep: UInt32 = 0xE000_0290
    private let prepare: @MainActor () async -> Void
    private let staysAwake: @MainActor () -> Void
    private var connection: io_connect_t = 0
    private var notifier: io_object_t = 0
    private var port: IONotificationPortRef?

    /// Lives as long as the app.
    init(prepare: @escaping @MainActor () async -> Void, staysAwake: @escaping @MainActor () -> Void) {
        self.prepare = prepare; self.staysAwake = staysAwake
        connection = IORegisterForSystemPower(Unmanaged.passUnretained(self).toOpaque(), &port, { context, _, message, argument in
            guard let context else { return }
            let observer = Unmanaged<SleepObserver>.fromOpaque(context).takeUnretainedValue(), answer = Int(bitPattern: argument)
            MainActor.assumeIsolated { observer.received(message, answer: answer) }
        }, &notifier)
        if let port { IONotificationPortSetDispatchQueue(port, .main) }
    }
    private func received(_ message: UInt32, answer: Int) {
        switch message {
        case Self.canSleep: IOAllowPowerChange(connection, answer)
        case Self.willSleep: Task { await prepare(); IOAllowPowerChange(connection, answer) }
        case Self.willNotSleep: staysAwake()
        default: break
        }
    }
}
