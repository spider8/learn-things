import AppKit
import LearnCore
import SwiftUI

/// A box's read-only code: the font shrinks until the longest line fits and, only below the floor
/// (`CodeFit`), the box scrolls sideways, with the edge faded while there is more code over there.
/// The ideal width is that of the code at full size, which `wideBlock` uses. The background is up
/// to the box.
public struct CodeScroll: View {
    @Environment(\.searchHighlight) private var highlight
    @State private var width: CGFloat = 0
    let code: String
    /// The code font size when it fits, already scaled.
    let size: CGFloat
    var padding: CGFloat = 12
    var centered = false
    let colored: (CGFloat) -> AttributedString

    public init(_ code: String, size: CGFloat, padding: CGFloat = 12, centered: Bool = false, colored: @escaping (CGFloat) -> AttributedString) {
        self.code = code
        self.size = size
        self.padding = padding
        self.centered = centered
        self.colored = colored
    }

    public var body: some View {
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        let textWidth = (code as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
        let fitted = CodeFit.fontSize(full: size, textWidth: textWidth, available: width - 2 * padding)
        ScrollView(.horizontal) {
            Text(colored(fitted).highlighting(highlight))
                .lineSpacing(3)
                .textSelection(.enabled)
                .fixedSize()
                .padding(padding)
                .frame(minWidth: centered ? width : nil)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .horizontalScrollFade()
        .frame(minWidth: 0, idealWidth: textWidth + 2 * padding + 1, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
