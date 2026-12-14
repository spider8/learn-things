import CodeCore
import Foundation
import LearnCore

/// Os erros do compilador que mais aparecem para quem começa, explicados em poucas linhas, em
/// inglês e em português. A explicação completa, em inglês, vem do próprio rustc
/// (`Diagnostic.explanation`). As explicações ficam em `Resources/rust/<idioma>/glossary.json`,
/// com o código do erro como id.
public enum ErrorGlossary {
    public static func entry(_ code: String?, in language: AppLanguage) -> GlossaryEntry? {
        code.flatMap { table(language)[$0] }
    }

    public static func all(in language: AppLanguage) -> [GlossaryEntry] {
        table(language).values.sorted { $0.id < $1.id }
    }

    static func table(_ language: AppLanguage) -> [String: GlossaryEntry] {
        language == .pt ? portuguese : english
    }

    static let portuguese = load(.pt)
    static let english = load(.en)

    static func load(_ language: AppLanguage) -> [String: GlossaryEntry] {
        let entries = GlossaryEntry.load(from: GlossaryEntry.file(.rust, language))
        return Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
