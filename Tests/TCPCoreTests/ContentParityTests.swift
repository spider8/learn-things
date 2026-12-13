import Foundation
import Testing
@testable import TCPCore
import LearnCore

/// O curso existe em inglês e em português: os dois lados precisam ter as mesmas peças, os
/// mesmos testes e os mesmos capítulos, e nenhum pode ter sobrado no idioma do outro.

private let resources = StackSources.resourceDirectory
private let sources = try! StackSources.load(from: resources)
private let runner = NetworkRunner(sources: sources)
private let en = try! CheckpointBook.load(from: resources, sources: sources, language: .en)
private let pt = try! CheckpointBook.load(from: resources, sources: sources, language: .pt)
private let httpEN = try! CheckpointBook.load(from: resources, sources: sources, part: .http, language: .en)
private let httpPT = try! CheckpointBook.load(from: resources, sources: sources, part: .http, language: .pt)
/// As duas partes juntas, na mesma ordem nos dois idiomas.
private let allEN = en.checkpoints + httpEN.checkpoints
private let allPT = pt.checkpoints + httpPT.checkpoints

private func chapters(_ language: AppLanguage) throws -> [Reading] {
    try Part.allCases.flatMap { try Reading.loadAll(from: resources, part: $0, language: language) }
}

/// Acentos do português e palavras que não aparecem em inglês técnico.
private var portuguese: Regex<(Substring, Substring?)> { /[ãõçáéíóúâêôàÃÕÇÁÉÍÓÚÂÊÔ]|\b(não|uma|que|para|dos|das|você|está|são|mas|pelo|pela|quando|então|ainda|depois|antes|isso|esta|este)\b/
    .ignoresCase() }
/// Palavras de função do inglês, que não aparecem em prosa portuguesa.
private var english: Regex<(Substring, Substring)> { /\b(the|and|with|which|when|is|are|of|this|that|you|your)\b/ }

private func prose(_ markdown: String) -> String {
    markdown
        .replacing(/```[\s\S]*?```/, with: "")
        .replacing(/`[^`]*`/, with: "")
        .replacing(/\*[^*\s][^*]*\*/, with: "") // termos em itálico, como *additive increase*
}

private func withoutComments(_ code: String) -> String {
    code.replacing(/\/\*[\s\S]*?\*\//, with: "")
        .replacing(/\/\/[^\n]*/, with: "")
        .split(whereSeparator: \.isWhitespace)
        .joined(separator: " ")
}

private func file(_ language: AppLanguage, _ path: String) throws -> String {
    try String(contentsOf: resources.appendingPathComponent(language.rawValue).appendingPathComponent(path), encoding: .utf8)
}

@Test func detectorsCatchTheOtherLanguage() {
    #expect("mas o ack chega depois".firstMatch(of: portuguese) != nil)
    #expect("the ack arrives later".firstMatch(of: portuguese) == nil)
    #expect("o ack is late".firstMatch(of: english) != nil)
    #expect("o ack chega atrasado".firstMatch(of: english) == nil)
}

@Test func checkpointsMatchAcrossLanguages() throws {
    #expect(allEN.map(\.id) == allPT.map(\.id))
    for (a, b) in zip(allEN, allPT) {
        #expect(a.number == b.number, "\(a.id)")
        #expect(a.pieces == b.pieces, "\(a.id)")
        #expect(a.view == b.view, "\(a.id)")
        #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
        #expect(a.reading?.rules.count == b.reading?.rules.count, "\(a.id): regras")
        #expect(a.summary.components(separatedBy: "\n\n").count == b.summary.components(separatedBy: "\n\n").count, "\(a.id): parágrafos do enunciado")
        #expect(withoutComments(a.starter) == withoutComments(b.starter), "\(a.id): o código inicial difere além dos comentários")
        #expect(withoutComments(a.solution) == withoutComments(b.solution), "\(a.id): a solução difere além dos comentários")
    }
}

@Test(arguments: allEN.map(\.id))
func everyTestExistsInBothLanguages(id: String) async throws {
    let a = try #require(allEN.first { $0.id == id }), b = try #require(allPT.first { $0.id == id })
    let namesEN = await runner.testNames(a, language: .en)
    let namesPT = await runner.testNames(b, language: .pt)
    #expect(!namesEN.isEmpty)
    #expect(namesEN.count == namesPT.count)
    #expect(Set(namesEN).count == namesEN.count, "nomes de teste repetidos em inglês")
}

@Test func chaptersMatchAcrossLanguages() throws {
    let a = try chapters(.en)
    let b = try chapters(.pt)
    #expect(a.map(\.id) == b.map(\.id))
    for (x, y) in zip(a, b) {
        let headings = { (text: String) in text.split(separator: "\n").filter { $0.hasPrefix("## ") }.count }
        let blocks = { (text: String) in text.components(separatedBy: "```").count }
        #expect(headings(x.text) == headings(y.text), "\(x.id): seções")
        #expect(blocks(x.text) == blocks(y.text), "\(x.id): blocos de código")
    }
}

@Test func solutionsKeepOnlyTheirLanguageComments() {
    for (a, b) in zip(allEN, allPT) {
        for code in [a.solution, b.solution] {
            #expect(!code.contains("// en:") && !code.contains("// pt:"), "\(a.id)")
        }
        #expect(a.solution.firstMatch(of: portuguese) == nil, "\(a.id): solução em inglês com português")
    }
    #expect(pt.checkpoint(id: "sender")!.solution.contains("// Janela zero vale 1"))
    #expect(en.checkpoint(id: "sender")!.solution.contains("// Zero window counts as 1"))
}

@Test func englishContentHasNoPortuguese() throws {
    var texts: [(String, String)] = []
    for (part, book) in [("", en), ("http/", httpEN)] {
        for checkpoint in book.checkpoints {
            let dir = part + "checkpoints/\(checkpoint.id)/"
            for name in ["checkpoint.json", "starter.ts", "tests.ts"] {
                texts.append((dir + name, try file(.en, dir + name)))
            }
        }
        let readings = resources.appendingPathComponent(AppLanguage.en.rawValue).appendingPathComponent(part + "readings").path
        for name in try FileManager.default.contentsOfDirectory(atPath: readings) {
            texts.append((part + "readings/" + name, try file(.en, part + "readings/" + name)))
        }
    }
    for (path, text) in texts {
        for (n, line) in text.split(separator: "\n").enumerated() {
            if let hit = line.firstMatch(of: portuguese) {
                Issue.record("en/\(path):\(n + 1): \"\(hit.output.0)\" em \(line.prefix(100))")
            }
        }
    }
}

@Test func portugueseProseHasNoEnglish() throws {
    var texts: [(String, String)] = []
    for checkpoint in allPT {
        texts.append((checkpoint.id + " (enunciado)", checkpoint.summary))
        texts += checkpoint.hints.map { (checkpoint.id + " (dica)", $0) }
        if let reading = checkpoint.reading {
            texts.append((checkpoint.id + " (leitura)", reading.text))
            texts += reading.rules.map { (checkpoint.id + " (regra)", $0) }
        }
    }
    for chapter in try chapters(.pt) {
        texts.append((chapter.id, chapter.title + "\n" + chapter.summary + "\n" + chapter.text))
    }
    for (place, text) in texts {
        for line in prose(text).split(separator: "\n") {
            if let hit = line.firstMatch(of: english) {
                Issue.record("pt/\(place): \"\(hit.output.0)\" em \(line.prefix(100))")
            }
        }
    }
}

/// Cada `t("inglês", "português")` do código: o inglês sem português, o português sem inglês.
@Test func interfaceStringsAreInTheirLanguage() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let pair = /[.\s(]t\(\s*"((?:[^"\\]|\\.)*)"\s*,\s*"((?:[^"\\]|\\.)*)"\s*\)/
    var count = 0
    for folder in ["Sources/TCPCore", "Sources/BuildYourTCP"] {
        let dir = root.appendingPathComponent(folder)
        for name in try FileManager.default.contentsOfDirectory(atPath: dir.path) where name.hasSuffix(".swift") {
            let code = try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
            for match in code.matches(of: pair) {
                count += 1
                let (a, b) = (String(match.output.1), String(match.output.2))
                let codeless = { (s: String) in s.replacing(/\\\([^)]*\)/, with: "").replacing(/`[^`]*`/, with: "") }
                if let hit = codeless(a).firstMatch(of: portuguese) {
                    Issue.record("\(name): \"\(hit.output.0)\" no inglês de \"\(a)\"")
                }
                if let hit = codeless(b).firstMatch(of: english) {
                    Issue.record("\(name): \"\(hit.output.0)\" no português de \"\(b)\"")
                }
            }
        }
    }
    #expect(count > 200)
}
