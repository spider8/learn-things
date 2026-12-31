import DatabaseCore
import LearnCore
import LearnUI
import SwiftUI

/// One color per page type, the same on the map, in the tree, in the inspector and in the test figures.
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

    /// The areas inside a page.
    static let header = TokenPalette.number
    static let pointers = TokenPalette.op
    static let cells = TokenPalette.identifier
    static let fileHeader = Theme.tertiary
}

extension Theme {
    /// The console history never gets smaller than this: the last command with its result.
    static let consoleHistoryMin: CGFloat = 150
    /// The pocket database's map, tree or log.
    static let fileViewMin: CGFloat = 200
    /// The result of Power failure. The cache picker doesn't shrink below its labels, and in
    /// Portuguese they ask for 340 points, plus the card's margins.
    static let crashResultMin: CGFloat = 370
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
