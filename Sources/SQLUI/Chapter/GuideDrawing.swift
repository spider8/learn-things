import LearnCore
import LearnUI
import SwiftUI

/// O cartão de uma figura desenhada pelo app, com o mesmo cabeçalho e a mesma legenda das em SVG.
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
                    .frame(maxWidth: .infinity)
                FigureCaption(html: caption)
            }
        }
    }
}
