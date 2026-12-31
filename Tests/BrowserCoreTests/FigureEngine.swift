import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore

/// Runs a JavaScript snippet with the reference engine in `P` and the helpers from the hand-written
/// piece tests, and reads what it returns. This is what the figures are checked against.
func reference<T: Decodable & Sendable>(_ script: String, as type: T.Type = T.self) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        let scripts = [("fonts", sources.fonts), ("kernel", sources.kernel), ("pieces", sources.pieces),
                       ("webkitcases", sources.webkitCases), ("html5lib", sources.html5lib), ("urlcases", sources.urlCases),
                       ("testkit", sources.testkit), ("reference", sources.reference)]
        for (name, source) in scripts {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("""
            const P = __reference;
            const find = (node, tag) => node.tag === tag ? node : (node.children || []).map(c => find(c, tag)).find(Boolean);
            const boxFor = (box, el) => box.node === el ? box : box.children.map(c => boxFor(c, el)).find(Boolean);
            JSON.stringify((function () { \(script) })())
            """)
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    let text = try #require(output)
    try #require(!text.hasPrefix("exception"), "\(text)")
    return try JSONDecoder().decode(type, from: Data(text.utf8))
}

func js(_ text: String) -> String { PieceRunner.jsString(text) }
func js(_ texts: [String]) -> String { "[" + texts.map(js).joined(separator: ", ") + "]" }
