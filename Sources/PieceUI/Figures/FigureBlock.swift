import LearnUI
import SwiftUI

/// A fenced block of a text: a course figure with its caption, or code.
struct FencedBlock: View {
    @Environment(\.courseFigures) private var figures
    let info: String
    let text: String
    /// The font size of the surrounding text, already scaled.
    let size: CGFloat
    var padding: CGFloat = 12

    var body: some View {
        if let id = CourseFigures.id(fence: info), let drawing = figures?.draw(id) {
            FigureCard(drawing, caption: text, size: size, margin: (padding * 1.25).rounded())
        } else {
            CodeBox(code: text, language: info, size: size, padding: padding)
        }
    }
}
