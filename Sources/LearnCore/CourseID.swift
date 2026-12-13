import Foundation

/// Os seis cursos do app, na ordem das Boas-vindas. O valor bruto nomeia a pasta de conteúdo
/// (`Resources/<id>`), a pasta de progresso e o prefixo das rotas (`rust/chapter:ownership`).
public enum CourseID: String, CaseIterable, Codable, Sendable, Identifiable {
    case tcp, sql, parsers, rust, go, shell

    public var id: String { rawValue }

    /// O nome do curso, como o app avulso se chamava em cada idioma.
    public func title(_ language: AppLanguage) -> String {
        switch self {
        case .tcp: language.t("Build Your TCP", "TCP do zero")
        case .sql: language.t("Learn SQL", "SQL a fundo")
        case .parsers: "Parsers"
        case .rust: "Learn Rust"
        case .go: "Learn Go"
        case .shell: "Learn Shell"
        }
    }

    public func tagline(_ language: AppLanguage) -> String {
        switch self {
        case .tcp: language.t("from bytes to a router, in a pocket network", "do byte ao roteador, numa rede de bolso")
        case .sql: language.t("from query to disk", "da consulta ao disco")
        case .parsers: language.t("from text to tree", "do texto à árvore")
        case .rust: language.t("Rust with the compiler at your side", "Rust com o compilador ao lado")
        case .go: language.t("Go with the compiler at your side", "Go com o compilador ao lado")
        case .shell: language.t("shell scripts, from printf to functions", "scripts de shell, do printf às funções")
        }
    }

    /// As letras do ícone pequeno do curso.
    public var monogram: String {
        switch self {
        case .tcp: "TCP"
        case .sql: "SQL"
        case .parsers: "{ }"
        case .rust: "Rs"
        case .go: "Go"
        case .shell: "$_"
        }
    }

    /// A pasta em `Application Support` do app avulso, de onde o progresso é copiado na
    /// primeira vez que o curso abre aqui.
    public var legacySupportFolder: String {
        switch self {
        case .tcp: "TCPdoZero"
        case .sql: "SQLaFundo"
        case .parsers: "Parsers"
        case .rust: "LearnRust"
        case .go: "LearnGo"
        case .shell: "LearnShell"
        }
    }
}
