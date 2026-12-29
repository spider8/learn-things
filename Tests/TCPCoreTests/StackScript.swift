import Foundation
import JavaScriptCore
import Synchronization
@testable import TCPCore

/// As peças de referência soltas, para conferir uma figura contra elas sem montar a rede inteira.
struct StackScript {
    let context: JSContext
    struct Failure: Error, CustomStringConvertible { let description: String }

    /// O JavaScript já compilado, por troca: o sucrase é a parte cara.
    private static let compiled = Mutex<[String: String]>([:])

    /// - edit: um trecho de `stack.ts` trocado, para ligar ou desligar uma regra.
    init(edit: (find: String, replace: String)? = nil) throws {
        context = JSContext()!
        context.evaluateScript(try Self.compiled.withLock { cache in
            if let known = cache[edit?.find ?? ""] { return known }
            let script = try Self.compile(edit)
            cache[edit?.find ?? ""] = script
            return script
        })
        if let error = context.exception { throw Failure(description: error.toString()) }
    }

    private static func compile(_ edit: (find: String, replace: String)?) throws -> String {
        let sources = try StackSources.load(from: StackSources.resourceDirectory)
        var stack = sources.stack
        if let edit {
            guard stack.contains(edit.find) else { throw Failure(description: "a peça mudou: \(edit.find)") }
            stack = stack.replacingOccurrences(of: edit.find, with: edit.replace)
        }
        let compiler = JSContext()!
        compiler.evaluateScript("var self = this;")
        compiler.evaluateScript(sources.sucrase)
        return compiler.objectForKeyedSubscript("__tsStrip").call(withArguments: [stack])!.toString()!
    }

    /// Roda o trecho dentro de uma função e lê o JSON que ela devolve.
    func run<T: Decodable>(_ body: String, as type: T.Type = T.self) throws -> T {
        let text = context.evaluateScript("JSON.stringify((() => { \(body) })())")?.toString() ?? ""
        if let error = context.exception { throw Failure(description: error.toString()) }
        return try JSONDecoder().decode(T.self, from: Data(text.utf8))
    }
}
