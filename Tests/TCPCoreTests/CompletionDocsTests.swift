import AppKit
import Testing
import LearnCore
import PieceCore
@testable import LearnUI
@testable import TCPCore

/// O que o autocomplete diz das peças prontas da pilha.
@MainActor
struct CompletionDocsTests {
    private func items(_ code: String, _ language: AppLanguage) throws -> [CompletionItem] {
        let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
        return try #require(runner.pieces.completer(language).complete(code, at: (code as NSString).length, requested: false)).items
    }

    @Test func theQueueMethodsAreExplainedInTheActiveLanguage() throws {
        let code = "function f(s: ByteStream) { s."
        for (language, doc) in [(AppLanguage.en, "How many bytes push still accepts now."), (.pt, "Quantos bytes push ainda aceita agora.")] {
            let found = try items(code, language)
            #expect(found.first { $0.name == "availableCapacity" }?.doc == doc)
            #expect(found.allSatisfy { !$0.doc.contains("en:") && !$0.doc.contains("pt:") })
        }
        // O comentário sem etiqueta existe só em português e fala do curso.
        #expect(try items(code, .en).first { $0.name == "hasError" }?.doc == "")
    }

    @Test func aCutSignatureIsShownWholeAboveTheDoc() {
        let long = "insert(firstIndex: number, data: string, isLastSubstring: boolean, somethingElse: Map<number, string>): void"
        let view = CompletionView { _ in }
        view.show([CompletionItem(name: "insert", kind: .method, signature: long, doc: "Guarda `data`."),
                   CompletionItem(name: "peek", kind: .method, signature: "peek(): string", doc: "O que está na fila.")],
                  pointSize: 13, keepingWidth: false, language: .pt)
        #expect(view.doc.stringValue == long + "\nGuarda data.")
        view.select(1)
        #expect(view.doc.stringValue == "O que está na fila.")
    }
}
