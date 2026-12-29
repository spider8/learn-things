import Foundation
import JavaScriptCore
import PieceCore
import Testing
@testable import DatabaseCore

/// Roda um JavaScript com o motor inteiro de referência e decodifica o que ele devolve: é com isto
/// que os testes das figuras conferem o que elas mostram.
func engineShot<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let scripts = [
        ("kernel", sources.kernel), ("pieces", sources.pieces), ("sql", sources.sql), ("query", sources.query), ("wal", sources.wal),
        ("closer", sources.closer), ("alter", sources.alter), ("shm", sources.shm), ("commands", sources.commands), ("processes", sources.processes),
    ]
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in scripts {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}
