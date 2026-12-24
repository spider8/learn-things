import AppKit
import LearnCore
import SwiftUI

/// O código só de leitura de uma caixa: a letra encolhe até a linha mais longa caber e, só abaixo do
/// piso (`CodeFit`), a caixa rola de lado, com a borda esmaecida enquanto há mais código para lá. A
/// largura ideal é a do código no corpo cheio, que o `wideBlock` usa. O fundo fica por conta da caixa.
public struct CodeScroll: View {
    @Environment(\.searchHighlight) private var highlight
    @State private var width: CGFloat = 0
    let code: String
    /// O corpo do código quando ele cabe, já na escala.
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
