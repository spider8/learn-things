import Foundation
import JavaScriptCore
import Synchronization

/// Interrupts JavaScript that ran past the deadline. The deadline is CPU time of the thread running
/// the JavaScript, not wall-clock time: on a loaded machine, the cut comes later.
///
/// Uses `JSContextGroupSetExecutionTimeLimit`, which exists in the system JavaScriptCore but isn't
/// in the public header; so it is looked up with `dlsym`. The callback runs once, when the deadline
/// ends: if it returns false JavaScriptCore doesn't arm again, so the deadline is always the whole
/// one and cancellation is checked between one test and the next. With a `StopSignal`, the deadline
/// is armed in slices: at the end of each the callback checks the signal and arms the next.
public final class Watchdog {
    private typealias ShouldTerminate = @convention(c) (OpaquePointer?, UnsafeMutableRawPointer?) -> Bool
    private typealias SetLimit = @convention(c) (OpaquePointer?, Double, ShouldTerminate?, UnsafeMutableRawPointer?) -> Void
    private typealias ClearLimit = @convention(c) (OpaquePointer?) -> Void

    private static let setLimit: SetLimit? = symbol("JSContextGroupSetExecutionTimeLimit")
    private static let clearLimit: ClearLimit? = symbol("JSContextGroupClearExecutionTimeLimit")

    private static func symbol<T>(_ name: String) -> T? {
        // RTLD_DEFAULT: JavaScriptCore is already loaded in the process.
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return unsafeBitCast(sym, to: T.self)
    }

    public static var isAvailable: Bool { setLimit != nil }

    private let group: OpaquePointer?
    /// The deadline is over.
    public private(set) var fired = false
    /// The signal asked to stop before that.
    public private(set) var stopped = false
    private var signal: StopSignal?
    /// What is left of the deadline after the running slice.
    private var remaining: TimeInterval = 0

    /// A CPU slice: the time the Stop button may take to be served.
    private static let slice: TimeInterval = 0.1

    public init(context: JSContext) {
        group = JSContextGetGroup(context.jsGlobalContextRef)
    }

    public func arm(seconds: TimeInterval, stop signal: StopSignal? = nil) {
        fired = false
        stopped = false
        self.signal = signal
        remaining = seconds
        armNext()
    }

    public func disarm() {
        Self.clearLimit?(group)
        signal = nil
    }

    private func armNext() {
        let seconds = signal == nil ? remaining : min(remaining, Self.slice)
        remaining -= seconds
        let callback: ShouldTerminate = { _, info in
            guard let info else { return true }
            return Unmanaged<Watchdog>.fromOpaque(info).takeUnretainedValue().shouldTerminate()
        }
        Self.setLimit?(group, seconds, callback, Unmanaged.passUnretained(self).toOpaque())
    }

    private func shouldTerminate() -> Bool {
        if signal?.isSet == true {
            stopped = true
        } else if remaining > 0 {
            armNext()
            return false
        } else {
            fired = true
        }
        return true
    }
}

/// The request to stop JavaScript that is running on another thread. One per run.
public final class StopSignal: Sendable {
    private let requested = Mutex(false)

    public init() {}

    public var isSet: Bool { requested.withLock { $0 } }

    public func set() { requested.withLock { $0 = true } }
}
