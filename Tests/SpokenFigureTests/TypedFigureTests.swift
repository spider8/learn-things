import AppKit
import Foundation
import LearnCore
import SwiftUI
import Testing

/// O que acontece quando o aluno digita numa figura, em todos os cursos: nada, um espaço, um texto comprido demais, símbolos
/// que ela não conhece, um emoji. O que não coube não some calado: ou o campo diz o teto, ou a figura diz que não leu. E
/// nenhum texto empurra a figura para fora da coluna mais estreita.
///
/// A do GLR lia os sete primeiros tokens, deixava o resto no campo e dizia "aceita". O veredito de cada figura contra outra
/// conta está nos testes de cada curso (`TypedInputTests`, em Parsers). `TYPED=<pasta>` grava o que cada campo mostrou e uma
/// foto por texto.
@MainActor @Suite(.serialized) struct TypedFigureTests {
    private static let typed = ["", " ", String(repeating: "a", count: 300), String(repeating: "1+", count: 150), String(repeating: "9", count: 60), "a👩‍👩‍👧é<b>&", "123", "((((", "]"]

    /// O que uma figura diz de um texto que ficou inteiro no campo, mas não no desenho, ou que ela recusou inteiro.
    private static let excuse = /(?i)up to \d|até \d|too long|comprid|longer|does not fit|não cabe|more characters|mais \d+|\d+ more|not drawn|not shown|hidden|escondid|takes up|aceita até|only a |só (?:de )?a |not a number|não é um número|not an http|não é um endereço http|\d+ (?:bytes|characters|caracteres)/

    @Test(arguments: ["tcp", "database", "editor", "browser", "projection", "rust", "go", "shell", "sql", "parsers"].filter {
        ProcessInfo.processInfo.environment["COURSE"]?.split(separator: ",").map(String.init).contains($0) ?? true
    })
    func noFigureCutsInSilence(course: String) throws {
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface")
        let env = ProcessInfo.processInfo.environment, only = env["ONLY"]?.split(separator: ",").map(String.init)
        let figures = try Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { ($0, try SpokenFigureTests.views(course, $0)) })
        var seen: [String] = [], faults: [String] = []
        SpokenFigureTests.insideRunLoop {
            for language in AppLanguage.allCases {
                for (id, view) in figures[language]! where only?.contains(id) ?? true {
                    // Uma figura nova por campo: o que se digitou no primeiro não estraga a leitura do segundo.
                    @MainActor func fresh() -> NSView {
                        let host = SpokenFigureTests.show(view, language, width: 388)
                        Self.settle(host)
                        return host
                    }
                    for index in Self.fields(fresh()).indices {
                        let host = fresh()
                        for (turn, text) in Self.typed.enumerated() { autoreleasepool {
                            guard let field = Self.fields(host).dropFirst(index).first else { return }
                            Self.type(text, in: field)
                            Self.settle(host)
                            let shown = Self.fields(host).dropFirst(index).first?.stringValue ?? "", screen = SpokenFigureTests.read(host).flatMap(\.texts)
                            let says = screen.contains { $0 != shown && $0.contains(Self.excuse) }
                            seen.append("\(id)\t\(language.rawValue)\t\(index)\t\(text.prefix(24))\t\(shown.count)\t\(shown.prefix(40))\t\(screen.filter { $0 != shown && $0.contains(Self.excuse) }.prefix(3))")
                            if let folder = env["TYPED"], language == .en { SpokenFigureTests.photograph(host, "\(folder)/\(id)-\(index)-\(turn).png") }
                            if SpokenFigureTests.spill > 1 { faults.append("\(id) (\(language.rawValue)), campo \(index), \(text.prefix(12))…: a figura passa \(SpokenFigureTests.spill) pt da coluna") }
                            if shown != text, !says { faults.append("\(id) (\(language.rawValue)), campo \(index): \(text.prefix(12))… virou “\(shown.prefix(40))” e nada diz por quê") }
                            // Um desenho que mostra o texto inteiro também serve.
                            let draws = screen.contains { $0 != shown && $0.contains(text) } || screen.filter { $0.count == 1 && text.contains($0) }.count >= text.count
                            if shown == text, text.count > 100, !says, !draws { faults.append("\(id) (\(language.rawValue)), campo \(index): \(text.count) letras ficaram no campo e a figura não diz o que fez com elas") }
                        } }
                    }
                }
            }
        }
        SpokenFigureTests.window.contentView = nil
        if let folder = env["TYPED"] { try seen.joined(separator: "\n").write(toFile: folder + "/\(course).tsv", atomically: true, encoding: .utf8) }
        #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
    }

    private static func fields(_ view: NSView) -> [NSTextField] {
        ((view as? NSTextField).map { $0.isEditable && $0.isEnabled ? [$0] : [] } ?? []) + view.subviews.flatMap(fields)
    }

    /// Pelo editor do campo, como o teclado e a colagem fazem, e com Return no fim.
    private static func type(_ text: String, in field: NSTextField) {
        window.makeFirstResponder(field)
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.selectAll(nil)
        text.isEmpty ? editor.delete(nil) : editor.insertText(text, replacementRange: editor.selectedRange())
        settle(field)
        window.makeFirstResponder(nil)
    }

    private static var window: NSWindow { SpokenFigureTests.window }

    private static func settle(_ view: NSView) {
        for _ in 0..<3 {
            view.window?.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.004))
        }
    }
}
