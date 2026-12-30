import AppKit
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
import CodeUI
import CodeCore
@testable import ParsersCore
@testable import ParsersUI
@testable import ProjectionUI
@testable import RustUI
import RustCore
@testable import ShellUI
import ShellCore
@testable import SQLCore
@testable import SQLUI
@testable import TCPUI

/// O que o leitor de tela encontra numa figura, lido da árvore de acessibilidade da própria janela.
struct Said {
    let role: NSAccessibility.Role
    let label: String
    let value: String
    let help: String
    let enabled: Bool
    let node: AnyObject

    var texts: [String] { [label, value, help] }
}

/// Todas as figuras de todos os cursos, na voz do leitor de tela. `TURNS=60` também mexe nos controles, e `SPOKEN=<pasta>`
/// grava o que se ouviu, uma linha por elemento.
@MainActor @Suite(.serialized) struct SpokenFigureTests {
    static let courses: [(id: String, figures: CourseFigures, code: (any CodeLanguage)?)] = [
        ("tcp", TCPFigures.all, nil), ("database", DatabaseFigures.all, nil), ("editor", EditorFigures.all, nil), ("browser", BrowserFigures.all, nil),
        ("projection", ProjectionFigures.all, nil), ("rust", RustFigures.all, RustLanguage()), ("go", GoFigures.all, GoLanguage()), ("shell", ShellFigures.all, ShellLanguage()),
        ("sql", SQLFigures.all, nil),
    ]

    /// Uma janela só para todos os cursos: abrir e fechar centenas delas derruba o processo.
    static let window = {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 1200), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }()

    /// Quanto a figura na janela passa da largura que recebeu.
    static var spill: CGFloat = 0

    /// Uma figura na janela dos testes, com a altura que ela pede, como na rolagem do capítulo. `WIDE=388`, `BIG=1.5` e
    /// `LIGHT=1` mudam a largura, a letra e o tema das fotos.
    static func show(_ view: some View, _ language: AppLanguage, width: Double = 780) -> NSView {
        let env = ProcessInfo.processInfo.environment
        func number(_ name: String, _ usual: Double) -> Double { env[name].flatMap(Double.init) ?? usual }
        let wide = number("WIDE", width)
        let host = NSHostingView(rootView: view
            .environment(\.appLanguage, language).environment(\.accessibilityEnabled, true).environment(\.textScale, number("BIG", 1))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { spill = $0 - wide }
            .frame(width: wide).fixedSize(horizontal: false, vertical: true)
            .background(Color(nsColor: .textBackgroundColor)))
        window.appearance = NSAppearance(named: env["LIGHT"] == nil ? .darkAqua : .aqua)
        window.contentView = host
        return host
    }

    /// Espera a animação acabar: no meio dela a foto mostra dois textos, um por cima do outro.
    static func photograph(_ view: NSView, _ path: String) {
        for _ in 0..<12 {
            view.layoutSubtreeIfNeeded()
            view.window?.setContentSize(view.fittingSize)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        guard let photo = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: photo)
        try? photo.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
    }

    static func views(_ course: String, _ language: AppLanguage) throws -> [(String, AnyView)] {
        if course == "parsers" {
            let defaults = try #require(UserDefaults(suiteName: NSTemporaryDirectory() + "spoken-\(UUID().uuidString)"))
            let model = try ParsersUI.CourseModel(language: language, launch: LaunchOptions(defaults: defaults), study: .none(.parsers))
            return try ParsersCore.Guide.load(from: ParsersCore.ResourceLocator.directory(for: language)).chapters.flatMap(\.blocks).compactMap {
                if case .demo(let demo) = $0 { (demo.id, AnyView(DemoView(demo: demo).environment(model))) } else { nil }
            }
        }
        let c = courses.first { $0.id == course }!
        return c.figures.ids.map { ($0, AnyView(c.figures.draw($0)!.environment(\.courseFigures, c.figures).environment(\.codeLanguage, c.code))) }
    }

    @Test(arguments: ["tcp", "database", "editor", "browser", "projection", "rust", "go", "shell", "sql", "parsers"].filter {
        ProcessInfo.processInfo.environment["COURSE"]?.split(separator: ",").map(String.init).contains($0) ?? true
    })
    func figuresSpeakPlainly(course: String) throws {
        // O SwiftUI só monta a árvore quando alguém a pede.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let env = ProcessInfo.processInfo.environment
        let turns = env["TURNS"].flatMap(Int.init) ?? 0, only = env["ONLY"]?.split(separator: ",").map(String.init)
        var heard: [String] = [], faults: [String] = []
        let figures = try Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { ($0, try Self.views(course, $0)) })
        Self.insideRunLoop {
            for language in AppLanguage.allCases {
                for (id, view) in figures[language]! where only?.contains(id) ?? true {
                    let host = NSHostingView(rootView: view.environment(\.appLanguage, language).environment(\.accessibilityEnabled, true).frame(width: 780))
                    Self.window.contentView = host
                    var known = Set<String>()
                    Self.walk(host, language, turns: turns) { screen in
                        for said in screen {
                            let line = ([course, id, language.rawValue, said.role.rawValue] + said.texts).map { $0.replacing("\n", with: "⏎").replacing("\t", with: " ") }.joined(separator: "\t")
                            if known.insert(line).inserted { heard.append(line) }
                        }
                        for fault in Self.faults(screen, new: { known.insert($0).inserted }) where known.insert(fault).inserted { faults.append("\(id) (\(language.rawValue)): \(fault)") }
                    }
                }
            }
        }
        #expect(!heard.isEmpty)
        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
        if let folder = env["SPOKEN"] { try heard.joined(separator: "\n").write(toFile: folder + "/\(course).tsv", atomically: true, encoding: .utf8) }
    }

    /// Um botão apertado pela acessibilidade manda parar o laço de eventos em curso. Se for o do processo, os testes acabam
    /// ali mesmo, com código 0 e sem dizer nada: aqui quem para é um laço de dentro.
    static func insideRunLoop(_ body: @escaping () -> Void) {
        var done = false
        CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
            body()
            done = true
            // O aviso de que o prazo deste laço acabou foi gasto pelos de dentro: sem outro, ele dormia para sempre.
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
        while !done { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
        // O pedido de parada de um botão às vezes chega depois: que ainda encontre um laço daqui.
        for _ in 0..<20 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
    }

    // MARK: O que está errado

    private static let controls: Set<NSAccessibility.Role> = [.button, .radioButton, .radioGroup, .checkBox, .slider, .incrementor, .popUpButton, .menuButton, .textField, .textArea]

    private static let plurals = /(?:^|[^\w.,\/:+*×−-])1 (bytes|bits|words|palavras|lines|linhas|items|itens|rows|pages|páginas|letters|letras|times|vezes|steps|passos|characters|caracteres|spaces|espaços|calls|chamadas|nodes|nós|cells|células|trees|árvores|tokens|states|estados|runes|runas|values|valores|elements|elementos|files|arquivos|pieces|pedaços|segments|segmentos|quadros|points|pontos)\b/

    private static func faults(_ screen: [Said], new isNew: (String) -> Bool) -> [String] {
        let visible = Set(screen.filter { $0.role == .staticText }.map(\.value).filter { $0.count > 30 })
        return screen.flatMap { said -> [String] in
            var faults: [String] = []
            let control = controls.contains(said.role)
            if control, said.label.isEmpty { faults.append("no name: \(said.role.rawValue) \(said.value)") }
            if !control, visible.contains(said.label) { faults.append("says the note twice: \(said.label)") }
            for text in said.texts where !text.isEmpty && isNew(text) {
                // O valor de um texto é o que está na tela, e ali a crase é código do Shell, do Go ou de um erro.
                if text != said.value || said.role != .staticText, text.contains(/\*\*[^\s*][^*]*\*\*|`[^`]+`/), !text.hasPrefix("error") { faults.append("markup: \(text)") }
                if text.contains(plurals) { faults.append("plural of 1: \(text)") }
            }
            return faults
        }
    }

    // MARK: O passeio

    /// Avança os passos até o fim. Com `turns`, aperta depois o controle menos usado e recomeça.
    private static func walk(_ host: NSView, _ language: AppLanguage, turns: Int, _ hear: ([Said]) -> Void) {
        func listen() -> [Said] {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.004))
            host.layoutSubtreeIfNeeded()
            let screen = read(host)
            hear(screen)
            return screen
        }
        let next = language.t("Next step", "Próximo passo")
        let player = [language.t("Play", "Reproduzir"), language.t("Pause", "Pausar"), language.t("Previous step", "Passo anterior"), language.t("Step", "Passo")]
        // Os passos são os mesmos nas duas línguas: sem `TURNS`, só o português os percorre.
        let limit = turns > 0 || language == .pt ? 40 : 0
        var used: [Int: Int] = [:], left = turns, steps = 0
        _ = listen()
        var screen = listen()
        while true {
            if steps < limit, let step = screen.first(where: { $0.label == next && $0.enabled }) {
                steps += 1
                _ = step.node.accessibilityPerformPress?()
                screen = listen()
                continue
            }
            let choices = screen.enumerated().filter { [.button, .radioButton, .checkBox, .slider, .incrementor].contains($0.element.role) && $0.element.enabled && !player.contains($0.element.label) }
            guard left > 0, let pick = choices.min(by: { used[$0.offset, default: 0] < used[$1.offset, default: 0] }) else { return }
            left -= 1
            steps = 0
            used[pick.offset, default: 0] += 1
            if pick.element.role == .slider || pick.element.role == .incrementor {
                for _ in 0..<12 {
                    _ = used[pick.offset]! % 2 == 1 ? pick.element.node.accessibilityPerformDecrement?() : pick.element.node.accessibilityPerformIncrement?()
                    screen = listen()
                }
            } else {
                _ = pick.element.node.accessibilityPerformPress?()
                screen = listen()
            }
        }
    }

    static func read(_ node: Any) -> [Said] {
        let node = node as AnyObject
        // Um `Text` com estilo devolve NSAttributedString onde o protocolo promete String.
        func text(_ name: String) -> String {
            guard node.responds(to: Selector((name))), let found = node.perform(Selector((name)))?.takeUnretainedValue() else { return "" }
            return (found as? NSAttributedString)?.string ?? "\(found)"
        }
        let label = text("accessibilityLabel")
        let said = Said(
            role: (node.accessibilityRole?() as NSAccessibility.Role?) ?? .unknown, label: label.isEmpty ? text("accessibilityTitle") : label,
            value: text("accessibilityValue"), help: text("accessibilityHelp"), enabled: node.isAccessibilityEnabled?() ?? true, node: node
        )
        // As setas de um incrementador e as de uma barra de rolagem são do sistema, sem nome próprio.
        return [said] + ([.incrementor, .scrollBar].contains(said.role) ? [] : node.accessibilityChildren?() ?? []).flatMap(read)
    }
}
