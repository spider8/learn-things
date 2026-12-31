import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Sidebar structure. Chapters follow the Parsers Guide; exercises come from the recursive descent playground.
enum Catalog {
    static func tokens(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.t("From text to tokens", "Do texto aos tokens"),
            color: Color.adaptive(dark: 0xF5A04A, light: 0x9A5800),
            items: [
                NavItem(route: .chapter("conceito"), title: language.t("What a parser does", "O que um parser faz"), symbol: "arrow.right"),
                NavItem(route: .chapter("lexico"), title: language.t("The lexer", "O lexer"), symbol: "character.cursor.ibeam"),
                NavItem(route: .chapter("tokenizador"), title: language.t("The tokenizer by hand", "O tokenizador à mão"), symbol: "scissors"),
                NavItem(route: .chapter("posicoes"), title: language.t("Positions and comments", "Posições e comentários"), symbol: "ruler"),
                NavItem(route: .chapter("strings"), title: language.t("Strings and escapes", "Textos e escapes"), symbol: "quote.opening"),
                NavItem(route: .chapter("contexto"), title: language.t("Tokens and context", "Tokens e contexto"), symbol: "square.stack"),
            ]
        )
    }

    static func grammars(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.t("From tokens to tree", "Dos tokens à árvore"),
            color: Color.adaptive(dark: 0xE8C547, light: 0x7A6200),
            items: [
                NavItem(route: .chapter("gramaticas"), title: language.t("Grammars", "Gramáticas"), symbol: "text.alignleft"),
                NavItem(route: .chapter("familias"), title: language.t("Two families", "Duas famílias"), symbol: "arrow.triangle.branch"),
            ]
        )
    }

    static func techniques(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.t("Techniques", "Técnicas"),
            color: Color.adaptive(dark: 0x4CC9C0, light: 0x0B7A6E),
            items: [
                NavItem(route: .chapter("descida-recursiva"), title: language.t("Recursive descent", "Descida recursiva"), symbol: "arrow.down"),
                NavItem(route: .chapter("ll1"), title: language.t("Table-driven LL(1)", "LL(1) por tabela"), symbol: "tablecells"),
                NavItem(route: .chapter("pratt"), title: "Pratt", symbol: "chart.bar"),
                NavItem(route: .chapter("lr"), title: language.t("LR and LALR", "LR e LALR"), symbol: "square.stack.3d.up"),
                NavItem(route: .chapter("lr-automato"), title: language.t("Building the LR table", "A construção da tabela LR"), symbol: "point.3.filled.connected.trianglepath.dotted"),
                NavItem(route: .chapter("peg"), title: language.t("PEG and packrat", "PEG e packrat"), symbol: "square.grid.2x2"),
                NavItem(route: .chapter("combinadores"), title: language.t("Combinators", "Combinadores"), symbol: "curlybraces"),
                NavItem(route: .chapter("generalizados"), title: language.t("Earley and GLR", "Earley e GLR"), symbol: "point.3.connected.trianglepath.dotted"),
            ]
        )
    }

    static func build(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.t("Build your parser", "Construa seu parser"),
            color: Color.adaptive(dark: 0x4A9CF5, light: 0x1F5FBF),
            items: [
                NavItem(route: .grammar, title: language.t("Grammar", "Gramática"), symbol: "pencil.line"),
                NavItem(route: .bench, title: language.t("Parsing bench", "Bancada de parsing"), symbol: "point.topleft.down.to.point.bottomright.curvepath"),
                NavItem(route: .chapter("producao"), title: language.t("Errors and recovery", "Erros e recuperação"), symbol: "exclamationmark.triangle"),
            ]
        )
    }

    static func reference(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.t("Reference", "Referência"),
            color: Theme.secondary,
            items: [
                NavItem(route: .chapter("comparativo"), title: language.t("Comparison", "Comparativo"), symbol: "tablecells"),
                NavItem(route: .chapter("mundo-real"), title: language.t("Who uses what", "Quem usa o quê"), symbol: "magnifyingglass"),
                NavItem(route: .library, title: language.t("Scanner library", "Biblioteca do Scanner"), symbol: "books.vertical"),
                NavItem(route: .chapter("glossario"), title: language.t("Glossary", "Glossário"), symbol: "book"),
                NavItem(route: .chapter("fontes"), title: language.t("Sources & reading", "Fontes e leituras"), symbol: "link"),
            ]
        )
    }

    /// Exercises that practice each chapter's topic.
    static let practice: [String: [String]] = [
        "conceito": ["hora", "calculadora"],
        "lexico": ["lexer-maximo"],
        "tokenizador": ["tok-posicoes", "tok-operadores"],
        "posicoes": ["tok-trivia"],
        "strings": ["tok-strings", "tok-erros"],
        "contexto": ["tok-indent", "tok-interpolacao", "tok-parser"],
        "gramaticas": ["subtracao", "precedencia", "potencia"],
        "descida-recursiva": ["literais", "binario", "numero", "parenteses", "setas"],
        "ll1": ["comandos", "first-follow", "ll1-laco"],
        "pratt": ["pratt-nucleo", "pratt-direita", "pratt-tabela", "pratt-led", "pratt-ternario", "shunting", "operadores"],
        "lr": ["lr-laco"],
        "lr-automato": ["lr-fecho"],
        "peg": ["setas", "packrat"],
        "generalizados": ["earley"],
        "producao": ["listas", "panico"],
        "mundo-real": ["json", "sql", "mini"],
    ]

    static let exercisesColor = TokenPalette.keyword

    static func readingSections(for language: AppLanguage) -> [NavSection] {
        [tokens(for: language), grammars(for: language), techniques(for: language)]
    }

    static func toolSections(for language: AppLanguage) -> [NavSection] {
        [build(for: language), reference(for: language)]
    }

    /// Reading chapters that count toward progress.
    static var chapterCount: Int { chapters(for: .en).count }

    /// Chapters in sidebar order, for "next chapter".
    static func chapters(for language: AppLanguage) -> [NavItem] {
        (readingSections(for: language) + toolSections(for: language)).flatMap(\.items).filter {
            if case .chapter = $0.route { return true } else { return false }
        }
    }

    static func item(for route: Route, language: AppLanguage) -> (section: NavSection, item: NavItem)? {
        for section in readingSections(for: language) + toolSections(for: language) {
            if let item = section.items.first(where: { $0.route == route }) {
                return (section, item)
            }
        }
        return nil
    }
}
