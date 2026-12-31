import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// The life of an owner or a reference: from the line where it is born to that of its last use,
/// counting from 1.
package struct Lifeline: Identifiable {
    /// `limit` belongs to nobody: it is the stretch over which a reference may be valid, the `'a`
    /// of a signature.
    package enum Kind { case owner, shared, exclusive, limit }

    package let name: String
    package let from: Int
    package let to: Int
    package let kind: Kind
    package var id: String { name }

    package init(_ name: String, from: Int, to: Int, kind: Kind) {
        self.name = name
        self.from = from
        self.to = to
        self.kind = kind
    }

    var tint: Color {
        switch kind {
        case .owner: TokenPalette.type
        case .shared: TokenPalette.identifier
        case .exclusive: TokenPalette.keyword
        case .limit: TokenPalette.number
        }
    }
}

/// The code with a bar per owner and per reference next to the lines where each one lives. Where
/// two that can't cross do cross, the line is highlighted in red, with the error code.
package struct Lifelines: View {
    @Environment(\.codeLanguage) private var language
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let program: String
    let lives: [Lifeline]
    let clash: (line: Int, code: String)?

    package init(_ program: String, lives: [Lifeline], clash: (line: Int, code: String)? = nil) {
        self.program = program
        self.lives = lives
        self.clash = clash
    }

    /// Without width for the text's type size, the drawing shrinks to the normal one; without width
    /// even for that, the bars come before the code, and only the code scrolls: the bars are what
    /// the figure wants to show.
    package var body: some View {
        ViewThatFits(in: .horizontal) {
            grid(12.5, bar: 58, scale)
            grid(11.5, bar: 46, scale)
            grid(11.5, bar: 40, min(scale, 1.2))
            grid(11, bar: 36, min(scale, 1))
            barsFirst(11, bar: 36, min(scale, 1.2))
        }
    }

    private func grid(_ size: CGFloat, bar: CGFloat, _ scale: CGFloat) -> some View {
        let lines = CodeLines.lines(of: program, size: size * scale.figureScale, language: language)
        return Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow(alignment: .bottom) {
                Color.clear.frame(width: 1, height: 1)
                ForEach(lives) { head($0, bar: bar, scale).gridColumnAlignment(.center) }
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { index, text in
                let number = index + 1
                GridRow {
                    HStack(spacing: 10) {
                        lineNumber(number, size, scale)
                        Text(text).fixedSize()
                        errorCode(at: number, scale)
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .padding(.trailing, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(number == clash?.line ? Theme.fail.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    ForEach(lives) { segment($0, at: number) }
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func barsFirst(_ size: CGFloat, bar: CGFloat, _ scale: CGFloat) -> some View {
        let lines = CodeLines.lines(of: program, size: size * scale.figureScale, language: language)
        let tall = size * scale.figureScale * 1.3 + 6
        // The header repeated, hidden, puts the code and the error band at the height of the bars.
        let space = lives.first.map { head($0, bar: bar, scale).hidden() }
        return HStack(alignment: .top, spacing: 0) {
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow(alignment: .bottom) {
                    Color.clear.frame(width: 1, height: 1)
                    ForEach(lives) { head($0, bar: bar, scale).gridColumnAlignment(.center) }
                }
                ForEach(lines.indices, id: \.self) { index in
                    GridRow {
                        lineNumber(index + 1, size, scale).frame(height: tall)
                        ForEach(lives) { segment($0, at: index + 1) }
                    }
                }
            }
            .fixedSize()
            OverflowHorizontalScroll {
                VStack(alignment: .leading, spacing: 0) {
                    space
                    ForEach(Array(lines.enumerated()), id: \.offset) { index, text in
                        HStack(spacing: 10) {
                            errorCode(at: index + 1, scale)
                            Text(text).fixedSize()
                        }
                        .padding(.horizontal, 10)
                        .frame(height: tall)
                    }
                }
            }
        }
        .background(alignment: .top) {
            VStack(spacing: 0) {
                space
                ForEach(lines.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(index + 1 == clash?.line ? Theme.fail.opacity(0.16) : .clear).frame(height: tall)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func head(_ life: Lifeline, bar: CGFloat, _ scale: CGFloat) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: life.name)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(life.tint)
            Text(role(life.kind))
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
        }
        .fixedSize()
        .padding(.horizontal, 3)
        .frame(minWidth: bar * scale.figureScale)
        .padding(.bottom, 5)
    }

    private func lineNumber(_ number: Int, _ size: CGFloat, _ scale: CGFloat) -> some View {
        Text(verbatim: "\(number)")
            .font(Theme.scaled(size - 1.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(number == clash?.line ? Theme.fail : Theme.secondary)
            .frame(minWidth: 18 * scale.figureScale, alignment: .trailing)
    }

    @ViewBuilder private func errorCode(at line: Int, _ scale: CGFloat) -> some View {
        if let clash, clash.line == line {
            Text(verbatim: clash.code)
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.fail)
                .fixedSize()
        }
    }

    private func segment(_ life: Lifeline, at line: Int) -> some View {
        GeometryReader { space in
            let middle = space.size.height / 2
            let top = line == life.from ? middle : 0
            let bottom = line == life.to ? middle : space.size.height
            if life.kind == .limit, (life.from...life.to).contains(line) {
                Rectangle().fill(life.tint.opacity(0.22))
                    .overlay(alignment: .leading) { Rectangle().fill(life.tint.opacity(0.7)).frame(width: 1) }
                    .overlay(alignment: .trailing) { Rectangle().fill(life.tint.opacity(0.7)).frame(width: 1) }
                    .frame(width: 18, height: max(bottom - top, 0))
                    .position(x: space.size.width / 2, y: (top + bottom) / 2)
            } else if (life.from...life.to).contains(line) {
                Rectangle().fill(life.tint.opacity(0.75))
                    .frame(width: 3, height: max(bottom - top, 0))
                    .position(x: space.size.width / 2, y: (top + bottom) / 2)
                if line == life.from {
                    Circle().fill(life.tint).frame(width: 10, height: 10).position(x: space.size.width / 2, y: middle)
                }
                if line == life.to {
                    Capsule().fill(life.tint).frame(width: 16, height: 3).position(x: space.size.width / 2, y: middle)
                }
            }
        }
    }

    private func role(_ kind: Lifeline.Kind) -> String {
        switch kind {
        case .owner: lang.t("owner", "dono")
        case .shared: "&"
        case .exclusive: "&mut"
        case .limit: lang.t("limit", "limite")
        }
    }

    private var spoken: String {
        let lives = lives.map { lang.t("\($0.name), \(role($0.kind)), from line \($0.from) to line \($0.to)", "\($0.name), \(role($0.kind)), da linha \($0.from) à \($0.to)") }
        let error = clash.map { [lang.t("line \($0.line) fails with \($0.code)", "a linha \($0.line) falha com \($0.code)")] } ?? []
        return (lives + error).joined(separator: ". ")
    }
}
