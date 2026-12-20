import Foundation
import JavaScriptCore

/// Interrompe o JavaScript que passou do prazo. O prazo é tempo de CPU da thread que roda o
/// JavaScript, não relógio de parede: com a máquina carregada, o corte chega mais tarde.
///
/// Usa `JSContextGroupSetExecutionTimeLimit`, que existe no JavaScriptCore do sistema mas
/// não está no cabeçalho público; por isso é buscada com `dlsym`. O callback roda uma vez,
/// quando o prazo acaba: se ele devolver false o JavaScriptCore não arma de novo, então o
/// prazo é sempre o inteiro e o cancelamento é conferido entre um teste e outro.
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
    public private(set) var fired = false

    public init(context: JSContext) {
        group = JSContextGetGroup(context.jsGlobalContextRef)
    }

    public func arm(seconds: TimeInterval) {
        fired = false
        let callback: ShouldTerminate = { _, info in
            if let info { Unmanaged<Watchdog>.fromOpaque(info).takeUnretainedValue().fired = true }
            return true
        }
        Self.setLimit?(group, seconds, callback, Unmanaged.passUnretained(self).toOpaque())
    }

    public func disarm() {
        Self.clearLimit?(group)
    }
}
