import LearnCore
import LearnUI
import SwiftUI

/// Um argumento como o programa o recebe.
struct ArgBox: Identifiable, Equatable {
    let id: String
    var text: String
    var tint: Color
    /// Some aos poucos: uma palavra vazia, um argumento já consumido.
    var faded: Bool

    init(_ text: String, id: String? = nil, tint: Color = ShellInk.argument, faded: Bool = false) {
        self.id = id ?? text
        self.text = text
        self.tint = tint
        self.faded = faded
    }

    /// Uma lista de textos, com o lugar de cada um como identidade.
    static func list(_ texts: [String], tint: Color = ShellInk.argument) -> [ArgBox] {
        texts.enumerated().map { ArgBox($1, id: String($0), tint: tint) }
    }
}

/// Uma lista de argumentos: uma caixa para cada um, com os espaços à vista e o número em cima. As caixas
/// quebram a linha, e a contagem vem embaixo.
struct ArgvBoxes: View {
    @Environment(\.appLanguage) private var lang
    let args: [ArgBox]
    /// O número da primeira caixa; nulo não numera.
    var first: Int?
    /// Como contar: "2 argumentos". Nulo não conta.
    var counts: Bool
    var alignment: HorizontalAlignment

    init(_ args: [ArgBox], first: Int? = nil, counts: Bool = true, alignment: HorizontalAlignment = .center) {
        self.args = args
        self.first = first
        self.counts = counts
        self.alignment = alignment
    }

    var body: some View {
        VStack(alignment: alignment, spacing: 5) {
            if args.isEmpty {
                SmallText(lang.t("(nothing)", "(nada)"), color: Theme.tertiary)
                    .padding(.vertical, first == nil ? 6 : 14)
            } else {
                FlowLayout(spacing: 5) {
                    ForEach(Array(args.enumerated()), id: \.element.id) { index, arg in
                        VStack(spacing: 2) {
                            if let first { SmallText("\(first + index)", color: Theme.secondary) }
                            ArgText(arg)
                        }
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                    }
                }
            }
            if counts { SmallText(Self.count(args.count, lang), color: Theme.text, strong: true) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.count(args.count, lang) + ": " + args.map { $0.text.isEmpty ? lang.t("empty", "vazio") : $0.text }.joined(separator: "; "))
    }

    static func count(_ count: Int, _ lang: AppLanguage) -> String {
        count == 1 ? lang.t("1 argument", "1 argumento") : lang.t("\(count) arguments", "\(count) argumentos")
    }
}

/// O texto de um argumento, com os espaços à vista. O vazio é uma caixa tracejada com a palavra.
struct ArgText: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let arg: ArgBox

    init(_ arg: ArgBox) { self.arg = arg }

    var body: some View {
        Group {
            if arg.text.isEmpty {
                SmallText(lang.t("empty", "vazio"), color: arg.tint)
            } else {
                Text(Self.dotted(arg.text))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 7)
        .frame(minHeight: 24 * scale.figureScale)
        .inkBox(arg.tint, lit: !arg.faded, dashed: arg.text.isEmpty)
        .opacity(arg.faded ? 0.45 : 1)
    }

    /// Um ponto no meio no lugar de cada espaço, mais fraco que as letras.
    static func dotted(_ text: String) -> AttributedString {
        text.reduce(into: AttributedString()) { all, char in
            var piece = AttributedString(visibleGlyph(char))
            if char == " " { piece.foregroundColor = Theme.tertiary }
            all += piece
        }
    }
}
