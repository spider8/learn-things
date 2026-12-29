import Foundation
import JavaScriptCore
import Synchronization

/// Interrompe o JavaScript que passou do prazo. O prazo é tempo de CPU da thread que roda o
/// JavaScript, não relógio de parede: com a máquina carregada, o corte chega mais tarde.
///
/// Usa `JSContextGroupSetExecutionTimeLimit`, que existe no JavaScriptCore do sistema mas
/// não está no cabeçalho público; por isso é buscada com `dlsym`. O callback roda uma vez,
/// quando o prazo acaba: se ele devolver false o JavaScriptCore não arma de novo, então o
/// prazo é sempre o inteiro e o cancelamento é conferido entre um teste e outro. Com um `StopSignal`,
/// o prazo é armado em fatias: no fim de cada uma o callback olha o sinal e arma a seguinte.
public final class Watchdog {
    private typealias ShouldTerminate = @convention(c) (OpaquePointer?, UnsafeMutableRawPointer?) -> Bool
    private typealias SetLimit = @convention(c) (OpaquePointer?, Double, ShouldTerminate?, UnsafeMutableRawPointer?) -> Void
    private typealias ClearLimit = @convention(c) (OpaquePointer?) -> Void

    private static let setLimit: SetLimit? = symbol("JSContextGroupSetExecutionTimeLimit")
    private static let clearLimit: ClearLimit? = symbol("JSContextGroupClearExecutionTimeLimit")

    private static func symbol<T>(_ name: String) -> T? {
        // RTLD_DEFAULT: o JavaScriptCore já está carregado no processo.
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return unsafeBitCast(sym, to: T.self)
    }

    public static var isAvailable: Bool { setLimit != nil }

    private let group: OpaquePointer?
    /// O prazo acabou.
    public private(set) var fired = false
    /// O sinal pediu para parar antes disso.
    public private(set) var stopped = false
    private var signal: StopSignal?
    /// O que falta do prazo depois da fatia que está correndo.
    private var remaining: TimeInterval = 0

    /// Uma fatia de CPU: o tempo que o botão Parar pode levar para ser atendido.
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

/// O pedido para parar um JavaScript que está rodando noutra thread. Um por execução.
public final class StopSignal: Sendable {
    private let requested = Mutex(false)

    public init() {}

    public var isSet: Bool { requested.withLock { $0 } }

    public func set() { requested.withLock { $0 = true } }
}
