import LearnUI
import SwiftUI

/// Chapter 27: security.
enum C27Figures: String, FigureGroup {
    case rowSecurity = "rls-rows"
    case privilege = "privilege-path"
    case lookup = "search-path-hijack"

    var body: some View {
        switch self {
        case .rowSecurity: RowSecurityFigure()
        case .privilege: PrivilegeFigure()
        case .lookup: LookupFigure()
        }
    }
}
