import LearnCore
import LearnUI
import SwiftUI

// O que as figuras do curso dividem.

extension AppLanguage {
    /// Um número com o separador de milhar do idioma.
    func number(_ value: Int) -> String { value.formatted(.number.locale(locale)) }
}

/// A letra de uma sessão, na cor que ela tem nos laboratórios.
struct SessionBadge: View {
    @Environment(\.textScale) private var scale
    let session: String
    var side: CGFloat = 20

    var body: some View {
        let tint = LabTimeline.color(of: session)
        Text(session)
            .font(Theme.scaled(side * 0.6, scale: scale, maxFactor: 1.4, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: side * scale.figureScale, height: side * scale.figureScale)
            .background(tint.opacity(0.2), in: .circle)
            .overlay(Circle().strokeBorder(tint.opacity(0.6)))
            .accessibilityHidden(true)
    }
}

/// SQL curto dentro de uma figura, com as cores do editor.
struct FigureSQL: View {
    @Environment(\.textScale) private var scale
    let code: String
    var size: CGFloat = 12

    init(_ code: String, size: CGFloat = 12) {
        self.code = code
        self.size = size
    }

    var body: some View {
        Text(CodePalette.attributed(code, size: size * min(scale, 1.5)))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Um interruptor pequeno com o rótulo ao lado, para ligar uma condição da figura.
struct FigureToggle: View {
    @Environment(\.textScale) private var scale
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(MarkdownText.attributed(title, size: 12.5 * min(scale, 1.4))).foregroundStyle(Theme.text)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .fixedSize()
    }
}

/// A raia de uma sessão numa linha do tempo que desce: um traço cheio enquanto a transação está
/// aberta, listrado enquanto ela espera, e um ponto no comando.
struct SessionRail: View {
    enum Track: Equatable { case closed, open, waiting }

    @Environment(\.textScale) private var scale
    let session: String
    let above: Track
    let below: Track
    var dot = false
    var failed = false

    static let width: CGFloat = 18

    var body: some View {
        let tint = LabTimeline.color(of: session)
        VStack(spacing: 0) {
            track(above, tint)
            track(below, tint)
        }
        .overlay {
            if dot {
                Circle().fill(failed ? Theme.fail : tint)
                    .frame(width: 10 * scale.figureScale, height: 10 * scale.figureScale)
            }
        }
        .frame(width: Self.width * scale.figureScale)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func track(_ track: Track, _ tint: Color) -> some View {
        switch track {
        case .closed: Rectangle().fill(Theme.hairline).frame(width: 1.5).frame(maxHeight: .infinity)
        case .open: Rectangle().fill(tint.opacity(0.85)).frame(width: 3).frame(maxHeight: .infinity)
        case .waiting: Stripes(tint: tint).frame(width: 9 * scale.figureScale).frame(maxHeight: .infinity)
        }
    }
}

/// Listras na diagonal: espera, espaço perdido, o que está parado.
struct Stripes: View {
    let tint: Color
    var spacing: CGFloat = 5

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tint.opacity(0.14)))
            var lines = Path()
            for x in stride(from: -size.height, to: size.width, by: spacing) {
                lines.move(to: CGPoint(x: x, y: size.height))
                lines.addLine(to: CGPoint(x: x + size.height, y: 0))
            }
            context.stroke(lines, with: .color(tint.opacity(0.75)), lineWidth: 1.6)
        }
        .accessibilityHidden(true)
    }
}
