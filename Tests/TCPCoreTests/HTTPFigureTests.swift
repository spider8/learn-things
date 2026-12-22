import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// Os exemplos das figuras de HTTP contra as peças de referência e a rede de bolso.

private let sources = try! StackSources.load(from: StackSources.resourceDirectory)
private let runner = NetworkRunner(sources: sources)

private func served(_ scenario: String, _ language: AppLanguage) async throws -> HTTPMessage {
    guard case .finished(let sim) = await runner.run(scenario: scenario, files: [], language: language, request: nil) else {
        throw EngineFailure.message("\(scenario) não terminou")
    }
    return HTTPMessage.parse(try #require(sim.flows.first?.http).response)
}

@Test func requestLineFigureCutsLikeThePiece() async throws {
    struct Parsed: Decodable {
        struct Line: Decodable { let method: String, target: String, version: String }
        let line: Line?
        let consumed: Int
    }
    for sketch in [RequestLineSketch.half, .whole] {
        let output = await runner.pieces.perform { () -> String? in
            guard let ctx = JSContext() else { return nil }
            for (name, source) in [("stack", sources.stack), ("http", sources.http)] {
                try? runner.pieces.load(PieceScript(name: name, source: source), into: ctx)
            }
            return ctx.evaluateScript("JSON.stringify(parseRequestLine(\(PieceRunner.jsString(sketch.arrived))))")?.toString()
        }
        let parsed = try JSONDecoder().decode(Parsed.self, from: Data(try #require(output).utf8))
        #expect(parsed.consumed == sketch.consumed)
        #expect(parsed.line.map { [$0.method, $0.target, "HTTP/\($0.version)"] } ?? [] == sketch.parts)
        #expect(String(sketch.arrived.utf8.dropFirst(parsed.consumed)) == sketch.rest)
    }
}

@Test(arguments: AppLanguage.allCases)
func grammarFigureShowsWhatTheServerSends(language: AppLanguage) async throws {
    let message = try await served("http-get", language)
    #expect(message.startLine == SampleResponse.start)
    #expect(message.fields.map { "\($0.name.lowercased()): \($0.value)" } == SampleResponse.fields(language))
}

@Test func pngFigureShowsTheSignatureAndItsDamage() async throws {
    let image = try await served("http-binary", .en)
    #expect(Array(image.bodyData.prefix(8)) == PNGDamage.signature)

    let text = String(PNGDamage.signature.map { Character(UnicodeScalar($0)) })
    func bytes(_ text: String) -> [UInt8] { text.unicodeScalars.map { UInt8($0.value) } }
    #expect(PNGDamage.eighthBit.arrived == PNGDamage.signature.map { $0 & 0x7F })
    #expect(PNGDamage.toUnix.arrived == bytes(text.replacing("\r\n", with: "\n")))
    #expect(PNGDamage.toWindows.arrived == bytes(text.replacingOccurrences(of: "(?<!\\r)\\n", with: "\r\n", options: .regularExpression)))
}
