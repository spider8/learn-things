import Foundation
import JavaScriptCore
import PieceCore
import Testing
@testable import DatabaseCore

/// Runs a JavaScript snippet with the kernel and the reference pieces, to check what a figure claims.
/// - pageSize: below 4096, makes pages that hold very little, like the ones in the figures.
func runPieces<T: Decodable & Sendable>(_ script: String, pageSize: Int = 4096, as type: T.Type) async throws -> T {
    let kernel = sources.kernel.replacing("var PAGE_SIZE = 4096;", with: "var PAGE_SIZE = \(pageSize);")
    try #require(pageSize == 4096 || kernel != sources.kernel, "o kernel mudou de tamanho de página")
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel-\(pageSize)", kernel), ("pieces", sources.pieces)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

func sqlite3(_ sql: String) throws -> String {
    let process = Process(), pipe = Pipe()
    process.executableURL = URL(filePath: "/usr/bin/sqlite3")
    process.arguments = [":memory:", sql]
    process.standardOutput = pipe
    try process.run()
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    return output.trimmingCharacters(in: .whitespacesAndNewlines)
}
