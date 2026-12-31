import Foundation
import Testing
@testable import PieceCore
import LearnCore

/// Every message a ready-made function throws, read from its code, has a Portuguese version.
struct ReadyMessagesTests {
    @Test(arguments: ["database/js/kernel.ts", "database/js/pieces.ts", "database/js/query.ts", "database/js/closer.ts", "database/js/alter.ts", "tcp/js/http.ts"])
    func everyMessageHasPortuguese(file: String) throws {
        let source = try String(contentsOf: LearnResources.root.appendingPathComponent(file), encoding: .utf8)
        let thrown = source.matches(of: /throw new \w*Error\((['`].*)\);/).map { Self.sample(String($0.1)) }
        #expect(!thrown.isEmpty)
        for message in thrown {
            #expect(ReadyMessages.text(message, in: .pt) != message, "no translation: \(message)")
            #expect(ReadyMessages.text(message, in: .en) == message)
        }
    }

    @Test func theValuesStayInTheSentence() {
        #expect(ReadyMessages.text("Disk.read(9): the file has 3 pages", in: .pt) == "Disk.read(9): o arquivo tem 3 páginas")
        #expect(ReadyMessages.text("removeCell(4): page 2 has 3 cells", in: .pt) == "removeCell(4): a página 2 tem 3 células")
        #expect(ReadyMessages.text("mensagem do aluno", in: .pt) == "mensagem do aluno")
    }

    @Test func aStepFromAReadyFunctionReadsInPortuguese() throws {
        let json = #"{"kind":"expect","label":"l","ok":false,"error":"RangeError: Disk.read(9): the file has 3 pages","within":"read"}"#
        let step = try JSONDecoder().decode(TestStep.self, from: Data(json.utf8))
        #expect(step.inWords(of: .pt).error?.hasPrefix("RangeError: Disk.read(9): o arquivo tem 3 páginas\n") == true)
        #expect(step.inWords(of: .en).error?.hasPrefix("RangeError: Disk.read(9): the file has 3 pages\n") == true)
    }

    @Test func aRawErrorOfTheEngineReadsInPortuguese() {
        #expect(EngineErrors.text("RangeError: getVarint: the varint at 0 runs past the end", in: .pt) == "RangeError: getVarint: o varint da posição 0 passa do fim")
        #expect(EngineErrors.text("RangeError: Out of bounds access", in: .pt) == "RangeError: a posição fica fora dos bytes")
        #expect(EngineErrors.text("Error: a minha mensagem", in: .pt) == "Error: a minha mensagem")
        #expect(EngineErrors.text("RangeError: Out of bounds access", in: .en) == "RangeError: Out of bounds access")
    }

    /// `'a ' + x + ' b'` and `` `a ${x} b` `` as they come out with a value in place of each expression.
    private static func sample(_ expression: String) -> String {
        if expression.hasPrefix("`") {
            return String(expression.dropFirst().dropLast()).replacingOccurrences(of: #"\$\{[^}]*\}"#, with: "7", options: .regularExpression)
        }
        return expression.components(separatedBy: " + ").map { $0.hasPrefix("'") ? String($0.dropFirst().dropLast()) : "7" }.joined()
    }
}
