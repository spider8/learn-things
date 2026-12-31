import Foundation
import JavaScriptCore
import LearnCore

public extension PieceRunner {
    /// The learner's files wrapped and the pieces swapped by name, in a single script, for a WebKit
    /// page that has already run `scripts` (the compiled references). Before going to the page,
    /// each file runs in a JavaScriptCore context with a time limit: one that throws or doesn't
    /// finish loading comes back as an error, and the page uses the reference. A top-level `class`
    /// or `function` is a global variable, and the assignment reaches whoever calls it by name. On
    /// the page each of the learner's loops has the `LoopGuard` time limit; here `loadLimit` does
    /// the cutting. After the script, `__pieces` has the pieces in use. Only on the runner's queue.
    func pageScript(installing mine: [MinePiece], after scripts: [String], loadLimit: TimeInterval,
                    language: AppLanguage) -> Result<String, CompileError> {
        let names: [String]
        do { names = try exportedNames() } catch { return .failure(CompileError(file: "", message: "\(error)", line: nil)) }
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else {
            return .failure(CompileError(file: "", message: EngineFailure.noContext.description, line: nil))
        }
        let watchdog = Watchdog(context: ctx)
        for js in scripts { ctx.evaluateScript(js) }

        var out = [LoopGuard.prelude(messages: mine.map { LoopGuard.message($0, language) }),
                   "var __user = [];", "var __pieces = Object.assign({}, __reference);"]
        ctx.evaluateScript(out.joined(separator: "\n") + "\n__loopLimit = Infinity;")
        let quiet = "{log(){},info(){},debug(){},warn(){},error(){}}"
        for (index, piece) in mine.enumerated() {
            let js: String
            switch strip(piece.file, language: language) {
            case .success(let code): js = guardingLoops(code, piece: index)
            case .failure(let error): return .failure(error)
            }
            let file = Self.wrap(js, names: names, console: quiet)
            let swaps = piece.names.filter(names.contains).map {
                "if (typeof __user[\(index)].\($0) === 'function') { \($0) = __user[\(index)].\($0); __pieces.\($0) = \($0); }"
            }
            watchdog.arm(seconds: loadLimit)
            ctx.evaluateScript(file, withSourceURL: URL(string: "user/\(piece.file.name).ts"))
            watchdog.disarm()
            if watchdog.fired {
                return .failure(CompileError(file: piece.file.name, message: language.t(
                    "The file did not finish loading: there is an infinite loop outside functions.",
                    "O arquivo não terminou de carregar: há um laço sem fim fora das funções."
                ), line: nil))
            }
            if let e = ctx.exception {
                return .failure(Self.compileError(e, file: piece.file.name, language: language))
            }
            ctx.evaluateScript(swaps.joined(separator: "\n"))
            out.append(file)
            out.append(contentsOf: swaps)
        }
        return .success(out.joined(separator: "\n"))
    }

    /// A text as a JavaScript literal that can go inside a `<script>`.
    static func jsString(_ text: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: [text], options: [])
        let array = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
        return String(array.dropFirst().dropLast()).replacingOccurrences(of: "</", with: "<\\/")
    }

    static func htmlEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
}
