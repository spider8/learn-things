import Foundation

/// Os cursos do app, na ordem das Boas-vindas. O valor bruto nomeia a pasta de conteúdo
/// (`Resources/<id>`), a pasta de progresso e o prefixo das rotas (`rust/chapter:ownership`).
public enum CourseID: String, CaseIterable, Codable, Sendable, Identifiable {
    case tcp, sql, parsers, rust, go, shell, database, editor, browser, projection

    public var id: String { rawValue }

    /// O nome do curso na tela. O de `tcp` cresceu para redes; o id e as pastas continuam os mesmos.
    public func title(_ language: AppLanguage) -> String {
        switch self {
        case .tcp: language.t("Networking", "Redes")
        case .sql: "SQL"
        case .parsers: language.t("Tokenizers and Parsers", "Tokenizers e Parsers")
        case .rust: "Rust"
        case .go: "Go"
        case .shell: "Shell"
        case .database: language.t("Database", "Banco de dados")
        case .editor: language.t("Editor", "Editor de texto")
        case .projection: language.t("3D Projection", "Projeção 3D")
        case .browser: language.t("Browser", "Navegador")
        }
    }

    public func tagline(_ language: AppLanguage) -> String {
        switch self {
        case .tcp: language.t("from the card's driver to HTTP, in a pocket network", "do driver da placa ao HTTP, numa rede de bolso")
        case .sql: language.t("from query to disk", "da consulta ao disco")
        case .parsers: language.t("from text to tree", "do texto à árvore")
        case .rust: language.t("Rust with the compiler at your side", "Rust com o compilador ao lado")
        case .go: language.t("Go with the compiler at your side", "Go com o compilador ao lado")
        case .shell: language.t("shell scripts, from printf to functions", "scripts de shell, do printf às funções")
        case .database: language.t("a relational database, from the bytes up", "um banco relacional, a partir dos bytes")
        case .editor: language.t("a Vim-like editor, from the text buffer up", "um editor como o Vim, a partir do buffer de texto")
        case .projection: language.t("from a point to an SVG engine", "de um ponto a um motor SVG")
        case .browser: language.t("from markup to pixels", "da marcação ao pixel")
        }
    }

    /// As letras do ícone pequeno do curso.
    public var monogram: String {
        switch self {
        case .tcp: "NET"
        case .sql: "SQL"
        case .parsers: "{ }"
        case .rust: "Rs"
        case .go: "Go"
        case .shell: "$_"
        case .database: "DB"
        case .editor: "vi"
        case .browser: "WEB"
        case .projection: "3D"
        }
    }

    /// A pasta em `Application Support` do app avulso, de onde o progresso é copiado na
    /// primeira vez que o curso abre aqui. Um curso que nasceu no Learn Things não tem.
    public var legacySupportFolder: String? {
        switch self {
        case .tcp: "TCPdoZero"
        case .sql: "SQLaFundo"
        case .parsers: "Parsers"
        case .rust: "LearnRust"
        case .go: "LearnGo"
        case .shell: "LearnShell"
        case .database, .editor, .browser, .projection: nil
        }
    }
}
