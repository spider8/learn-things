import AppKit
import CodeCore
import CodeUI
import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import GoUI
import GoCore
@testable import PieceUI
@testable import ProjectionUI
@testable import RustUI
import RustCore
@testable import ShellUI
import ShellCore
@testable import TCPUI

/// As figuras dos cursos de peças e de programação: todo bloco `figure` do texto tem desenho, e nenhum bloco de texto
/// é um diagrama digitado. Se o que a figura mostra é o que a peça faz, quem cobra é o teste do curso.

private struct Fence: Sendable {
    let file: String
    let info: String
    let body: String
    /// Num checkpoint o bloco sai no painel da direita; numa leitura, na largura do capítulo.
    let panel: Bool

    var figure: String? { info.hasPrefix("figure ") ? String(info.dropFirst("figure ".count)) : nil }
}

private let courses: [(id: String, figures: CourseFigures)] = [
    ("tcp", TCPFigures.all), ("database", DatabaseFigures.all), ("editor", EditorFigures.all),
    ("browser", BrowserFigures.all), ("projection", ProjectionFigures.all),
]
/// Nos de programação, o código dos capítulos é conferido em `CodeCoursesTests`.
private let languages: [String: any CodeLanguage] = ["rust": RustLanguage(), "go": GoLanguage(), "shell": ShellLanguage()]

private let codeCourses: [(id: String, figures: CourseFigures)] = [
    ("rust", RustFigures.all), ("go", GoFigures.all), ("shell", ShellFigures.all),
]

/// Todos os blocos cercados dos arquivos de um curso num idioma, na ordem dos arquivos: os do
/// Markdown e os de qualquer texto dentro de um JSON.
private func fences(_ course: String, _ language: AppLanguage) throws -> [Fence] {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Resources/\(course)/\(language.rawValue)")
    let files = try #require(FileManager.default.subpaths(atPath: root.path)).sorted()
    return try files.flatMap { file -> [Fence] in
        guard file.hasSuffix(".md") || file.hasSuffix(".json") else { return [] }
        let data = try Data(contentsOf: root.appending(path: file))
        let texts = file.hasSuffix(".md") ? [String(decoding: data, as: UTF8.self)] : strings(try JSONSerialization.jsonObject(with: data))
        return texts.filter { $0.contains("```") }.flatMap(MarkdownText.blocks).compactMap {
            guard case .code(let info, let body) = $0 else { return nil }
            return Fence(file: file, info: info, body: body, panel: file.hasSuffix(".json"))
        }
    }
}

private func strings(_ json: Any) -> [String] {
    switch json {
    case let text as String: [text]
    case let list as [Any]: list.flatMap(strings)
    case let object as [String: Any]: object.keys.sorted().flatMap { strings(object[$0]!) }
    default: []
    }
}

@Test(arguments: (courses + codeCourses).map(\.id))
func everyFigureIsUsedOnceInTheSameOrder(course: String) throws {
    let figures = try #require((courses + codeCourses).first { $0.id == course }?.figures)
    // Um id repetido em dois grupos passaria: a segunda figura nunca apareceria.
    #expect(Set(figures.ids).count == figures.ids.count, "\(figures.ids.sorted())")
    var orders: [[String]] = []
    for language in AppLanguage.allCases {
        let blocks = try fences(course, language)
        for block in blocks {
            guard let name = block.figure else { continue }
            #expect(!block.body.isEmpty && !block.body.contains("\n"), "\(language.rawValue)/\(block.file): a legenda de \(name) tem uma linha")
        }
        let used = blocks.compactMap(\.figure)
        #expect(used.sorted() == figures.ids.sorted(), "\(language.rawValue): as figuras citadas são as desenhadas, uma vez cada")
        orders.append(used)
    }
    #expect(orders[0] == orders[1])
}

/// Um bloco sem linguagem é, quase sempre, um diagrama digitado: vira figura. O que é texto de
/// propósito diz o que é: `ts`, `sql`, `console`, `text`.
@Test(arguments: courses.map(\.id))
func noFenceIsATypedDiagram(course: String) throws {
    for language in AppLanguage.allCases {
        for block in try fences(course, language) where block.figure == nil {
            let first = block.body.prefix(60)
            #expect(!block.info.isEmpty, "\(language.rawValue)/\(block.file): bloco sem linguagem: \(first)")
            #expect(block.body.firstMatch(of: /[\u{2500}-\u{257F}]/) == nil, "\(language.rawValue)/\(block.file): traços de desenho: \(first)")
        }
    }
}

/// Código sai colorido: um bloco numa linguagem sem realce sairia todo da mesma cor sem ninguém acusar.
@MainActor
@Test(arguments: courses.map(\.id))
func everyCodeFenceHasColor(course: String) throws {
    for language in AppLanguage.allCases {
        for block in try fences(course, language) where block.figure == nil && !["text", "console"].contains(block.info) {
            #expect(!CodePalette.spans(block.body, language: block.info).isEmpty, "\(language.rawValue)/\(block.file): \(block.info) sem realce")
        }
    }
}

/// A coluna de uma leitura na janela mínima com a letra a 150%: 460 pt, menos a margem dos lados e a do cartão.
/// Uma figura que pede mais encolhe a letra dela até 100%, e é nesse tamanho que ela tem de caber.
@MainActor
@Test(arguments: (courses + codeCourses).map(\.id))
func everyFigureFitsTheNarrowestColumn(course: String) throws {
    let figures = try #require((courses + codeCourses).first { $0.id == course }?.figures)
    // As do TCP cabem sem encolher. As outras pedem o que o cartão resolve.
    let scale: CGFloat = course == "tcp" ? 1.5 : 1, room: CGFloat = 376
    for language in AppLanguage.allCases {
        for block in try fences(course, language) where !block.panel {
            guard let name = block.figure else { continue }
            for step in [0, 99] {
                let view = try #require(figures.draw(name))
                    .environment(\.courseFigures, figures)
                    .environment(\.codeLanguage, languages[course])
                    .environment(\.appLanguage, language)
                    .environment(\.textScale, scale)
                    .environment(\.figureStep, step)
                let width = NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: room, height: 100_000)).width
                #expect(width <= room + 1, "\(language.rawValue)/\(name), passo \(step == 0 ? "primeiro" : "último"): pede \(width) pt")
            }
        }
    }
}

/// Um desenho largo demais não alarga a página: a letra dele encolhe até ele caber, e volta quando há lugar.
@MainActor
@Test func aWideDrawingShrinksInsteadOfWideningThePage() async throws {
    final class Seen { var width: CGFloat = 0 }
    struct Wide: View {
        @Environment(\.textScale) private var scale
        let seen: Seen
        var body: some View {
            Color.gray.frame(width: 330 * scale.figureScale, height: 20)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { seen.width = $0 }
        }
    }
    let seen = Seen()
    let host = NSHostingView(rootView: FigureCard(AnyView(Wide(seen: seen)), caption: "x", size: 17, margin: 18).environment(\.textScale, 1.5))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 412, height: 200), styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    func settle(_ width: CGFloat) async throws {
        window.setContentSize(NSSize(width: width, height: 200))
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
    }
    try await settle(412)
    #expect(seen.width > 330 && seen.width <= 376.5, "\(seen.width)")
    try await settle(700)
    #expect(abs(seen.width - 330 * 1.4) < 1, "\(seen.width)")
}

/// Com `FIGURES=<pasta>`, grava uma foto de cada figura, nas larguras de um capítulo ou do painel.
/// `ONLY=<ids separados por vírgula>` fotografa só essas, e `COURSE=<curso>`, só as de um curso.
/// `STEPS=<n,n>` mostra as figuras de passos (`FigureSteps`) em cada um deles, a contar de 0.
@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["FIGURES"] != nil))
func photographFigures() async throws {
    let environment = ProcessInfo.processInfo.environment
    let folder = URL(fileURLWithPath: environment["FIGURES"]!)
    let only = environment["ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
    let steps = environment["STEPS"].map { $0.split(separator: ",").map { Int($0) } } ?? [nil]
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for (course, figures) in courses + codeCourses where environment["COURSE"].map({ $0 == course }) ?? true {
        for language in AppLanguage.allCases {
            for block in try fences(course, language) {
                guard let name = block.figure, only?.contains(name) ?? true else { continue }
                let shots: [(width: CGFloat, dark: Bool, scale: CGFloat)] = block.panel
                    ? [(290, true, 1), (240, false, 1), (290, false, 1.5)]
                    : [(780, true, 1), (388, language == .pt, 1), (780, false, 1.5), (412, false, 1.5)]
                for shot in shots {
                    for step in steps {
                        let view = FigureCard(try #require(figures.draw(name)), caption: block.body, size: block.panel ? 13.5 : 17)
                            .environment(\.courseFigures, figures)
                            .environment(\.codeLanguage, languages[course])
                            .environment(\.appLanguage, language)
                            .environment(\.textScale, shot.scale)
                            .environment(\.figureStep, step)
                        let file = "\(name)-\(language.rawValue)-\(Int(shot.width))\(shot.scale > 1 ? "-big" : "")\(shot.dark ? "" : "-light")\(step.map { "-s\($0)" } ?? "").png"
                        try await photograph(view, width: shot.width, dark: shot.dark).write(to: folder.appending(path: file))
                    }
                }
            }
        }
    }
}

@MainActor
private func photograph(_ view: some View, width: CGFloat, dark: Bool) async throws -> Data {
    let host = NSHostingView(rootView: view.frame(width: width).padding(12).background(dark ? Color(hex: 0x1E1E1E) : .white))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width + 24, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    for _ in 0..<3 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(20))
        window.setContentSize(host.fittingSize)
    }
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    return try #require(bitmap.representation(using: .png, properties: [:]))
}
