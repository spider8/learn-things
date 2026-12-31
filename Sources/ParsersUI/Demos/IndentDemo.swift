import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "The indentation stack": five lines of Python whose start can be dragged. Beside them, the stack
/// after each line and the tokens the lexer puts before it.
struct IndentDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var lines = IndentStack.sample
    /// The line's indentation when the drag started.
    @State private var grabbed: Int?

    private static let deepest = 10
    private var unit: CGFloat { (room < 520 ? 6 : 10) * scale }

    var body: some View {
        let reading = IndentStack(lines)
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8, centered: true) {
                LabelText(app.t("last line", "última linha"), tracking: 1)
                ForEach([0, 2, 4], id: \.self) { indent in
                    Button(app.t("\(indent) spaces", "\(indent) espaços")) { lines = IndentStack.sample; lines[4].indent = indent }
                        .buttonStyle(ChipStyle(selected: lines.dropLast() == IndentStack.sample.dropLast() && lines[4].indent == indent))
                }
            }
            VStack(spacing: 6) {
                ForEach(lines.indices, id: \.self) { i in
                    row(i, i < reading.readings.count ? reading.readings[i] : nil)
                }
            }
            Text(summary(reading))
                .font(.system(size: 12.5 * scale))
                .foregroundStyle(reading.readings.last?.isError == true ? Theme.fail : Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: (room < 520 ? 50 : 34) * scale, alignment: .topLeading)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: lines)
    }

    private func summary(_ reading: IndentStack) -> String {
        if reading.readings.last?.isError == true {
            return app.t(
                "Error: unindent does not match any outer indentation level. The line stops at \(lines[reading.readings.count - 1].indent), and that number isn't on the stack.",
                "Erro: unindent does not match any outer indentation level. A linha para em \(lines[reading.readings.count - 1].indent), e esse número não está na pilha."
            )
        }
        return reading.atEnd == 0
            ? app.t("At the end of the file the stack is back to 0, and there is nothing left to close.", "No fim do arquivo a pilha voltou a 0, e não falta fechar nada.")
            : app.t("At the end of the file the lexer emits \(reading.atEnd) more DEDENT, one per level still open.", "No fim do arquivo o lexer emite mais \(reading.atEnd) DEDENT, um por nível ainda aberto.")
    }

    private func row(_ i: Int, _ reading: IndentStack.Reading?) -> some View {
        HStack(spacing: 10) {
            code(i, isError: reading?.isError == true)
                .frame(width: CGFloat(Self.deepest) * unit + 74 * scale, alignment: .leading)
            HStack(spacing: 3) {
                if let reading {
                    ForEach(Array(reading.stack.enumerated()), id: \.offset) { depth, indent in
                        Text("\(indent)")
                            .font(.system(size: 12 * scale, weight: .bold, design: .monospaced))
                            .foregroundStyle(depth == reading.stack.count - 1 ? Theme.onLink : Theme.text)
                            .frame(width: 22 * scale, height: 22 * scale)
                            .background(depth == reading.stack.count - 1 ? Theme.link : Theme.fillHover, in: RoundedRectangle(cornerRadius: 4))
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
            .frame(width: 84 * scale, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(app.t("Stack: ", "Pilha: ") + (reading?.stack.map(String.init).joined(separator: ", ") ?? app.t("not reached", "não alcançada")))
            marks(reading)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 40 * scale)
        .opacity(reading == nil ? 0.45 : 1)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1).offset(y: 3) }
    }

    @ViewBuilder private func marks(_ reading: IndentStack.Reading?) -> some View {
        let layout = room < 520 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 5))
        layout {
            ForEach(Array((reading?.marks ?? []).enumerated()), id: \.offset) { _, mark in
                let color = mark == .indent ? Theme.pass : TokenPalette.op
                Text(mark.rawValue)
                    .font(.system(size: 10.5 * scale, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color.opacity(0.7)))
                    .fixedSize()
                    .transition(.scale.combined(with: .opacity))
            }
            if reading?.isError == true {
                Label(app.t("error", "erro"), systemImage: "xmark.circle.fill").font(.system(size: 11 * scale, weight: .semibold)).foregroundStyle(Theme.fail).fixedSize()
            }
        }
    }

    /// The line with the indentation as a bar: dragging the line, or the screen reader's arrows,
    /// changes the indentation.
    private func code(_ i: Int, isError: Bool) -> some View {
        let line = lines[i]
        return HStack(spacing: 0) {
            ZStack {
                Rectangle().fill(Theme.link.opacity(0.14))
                if line.indent > 1 { Text("\(line.indent)").font(.system(size: 10 * scale, design: .monospaced)).foregroundStyle(Theme.secondary) }
            }
            .frame(width: CGFloat(line.indent) * unit, height: 26 * scale)
            HStack(spacing: 5) {
                Image(systemName: "line.3.horizontal").font(.system(size: 9 * scale)).foregroundStyle(Theme.secondary)
                Text(line.text).font(.system(size: 13 * scale, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
            }
            .padding(.horizontal, 7)
            .frame(height: 26 * scale)
            .background(Theme.node, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(isError ? Theme.fail : Theme.edge, lineWidth: isError ? 2 : 1))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1).onChanged { drag in
                let start = grabbed ?? line.indent
                grabbed = start
                lines[i].indent = min(max(start + Int((drag.translation.width / unit).rounded()), 0), Self.deepest)
            }.onEnded { _ in grabbed = nil })
            .pointerStyle(.frameResize(position: .leading))
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.text)
        .accessibilityValue(app.t("indented by \(line.indent)", "recuo de \(line.indent)"))
        .accessibilityAdjustableAction { direction in
            lines[i].indent = min(max(line.indent + (direction == .increment ? 1 : -1), 0), Self.deepest)
        }
    }
}
