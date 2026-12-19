import DatabaseCore
import LearnCore
import LearnUI
import SwiftUI

/// Uma cor por tipo de página, a mesma no mapa, na árvore, no inspector e nas figuras dos testes.
enum PagePalette {
    static func color(_ kind: PageKind) -> Color {
        switch kind {
        case .tableLeaf: TokenPalette.identifier
        case .tableInterior: TokenPalette.keyword
        case .indexLeaf: TokenPalette.string
        case .indexInterior: TokenPalette.type
        case .free: Theme.tertiary
        case .unknown: Theme.fail
        }
    }

    /// As áreas de uma página por dentro.
    static let header = TokenPalette.number
    static let pointers = TokenPalette.op
    static let cells = TokenPalette.identifier
    static let fileHeader = Theme.tertiary
}

extension PageKind {
    func name(_ language: AppLanguage) -> String {
        switch self {
        case .tableLeaf: language.t("table leaf", "folha de tabela")
        case .tableInterior: language.t("table interior", "interna de tabela")
        case .indexLeaf: language.t("index leaf", "folha de índice")
        case .indexInterior: language.t("index interior", "interna de índice")
        case .free: language.t("free", "livre")
        case .unknown: language.t("not a tree page", "não é página de árvore")
        }
    }
}

extension AppLanguage {
    /// "1 table" e "2 tables": o número com a palavra no singular ou no plural, em cada idioma.
    func count(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String {
        "\(n) " + (n == 1 ? t(en, pt) : t(enMany, ptMany))
    }
}
