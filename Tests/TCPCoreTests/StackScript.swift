import Foundation
import JavaScriptCore
import Synchronization
@testable import TCPCore

/// The reference pieces on their own, to check a figure against them without building the whole network.
struct StackScript {
    let context: JSContext
    struct Failure: Error, CustomStringConvertible { let description: String }

    /// The already compiled JavaScript, per replacement: sucrase is the expensive part.
    private static let compiled = Mutex<[String: String]>([:])

    /// - edit: a snippet of `stack.ts` replaced, to turn a rule on or off.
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

    /// Runs the snippet inside a function and reads the JSON it returns.
    func run<T: Decodable>(_ body: String, as type: T.Type = T.self) throws -> T {
        let text = context.evaluateScript("JSON.stringify((() => { \(body) })())")?.toString() ?? ""
        if let error = context.exception { throw Failure(description: error.toString()) }
        return try JSONDecoder().decode(T.self, from: Data(text.utf8))
    }
}
