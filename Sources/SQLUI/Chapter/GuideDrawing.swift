import LearnCore
import LearnUI
import SwiftUI

/// The card of a figure drawn by the app, with the same header and caption as the SVG ones.
struct GuideDrawingView: View {
    let id: String
    let number: Int?
    let title: String
    let caption: String

    var body: some View {
        TitledCard {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                FigureHeading(number: number, title: title)
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                SQLFigures.all.draw(id)
                    .environment(\.figureAccent, CourseID.sql.accessibleColor)
                    .fittingFigure()
                FigureCaption(html: caption)
            }
        }
    }
}
