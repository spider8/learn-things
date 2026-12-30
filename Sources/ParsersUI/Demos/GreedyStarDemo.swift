import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "A mesma expressão, duas leituras": o que a repetição leva de um texto, numa regex com retrocesso
/// e numa PEG. A barra embaixo das letras é o que a repetição segura; o marcador, a letra que falta.
struct GreedyStarDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var star = GreedyStar.bareStar
    @State private var text = "aaa"
    @State private var step = 0

    private static let maxLength = 8

    var body: some View {
        let regex = star.steps(text, by: .regex)
        let peg = star.steps(text, by: .peg)
        let messages = (0..<max(regex.count, peg.count)).map { message(regex, peg, $0) }
        VStack(alignment: .leading, spacing: 14) {
            controls
            TraceSteps(step: $step, messages: messages) { step in
                Columns(spacing: 14, stacked: room < 520) {
                    lane(app.t("Regex with backtracking", "Regex com retrocesso"), code: star.regex, steps: regex, at: step)
                    lane("PEG", code: star.peg, steps: peg, at: step)
                }
            }
            .id("\(star.id) \(text)")
        }
        .onChange(of: star) { text = sample; step = 0 }
        .onChange(of: text) { step = 0 }
    }

    private var sample: String {
        switch star.id {
        case "guard": "aab"
        case "plural": app.t("cats", "gatos")
        default: "aaa"
        }
    }

    private var controls: some View {
        FlowLayout(spacing: 12, centered: true) {
            HStack(spacing: 6) {
                LabelText(app.t("PEG", "PEG"), tracking: 1)
                ForEach(GreedyStar.all) { option in
                    Button(option.peg) { star = option }.buttonStyle(ChipStyle(selected: option == star))
                }
            }
            .fixedSize()
            HStack(spacing: 8) {
                LabelText(app.t("text", "texto"), tracking: 1)
                TextField(app.t("Text", "Texto"), text: $text)
                    .accessibilityLabel(app.t("Text", "Texto"))
                .onChange(of: text) { _, typed in
                    let kept = String(typed.lowercased().filter { $0.isASCII && $0.isLetter }.prefix(Self.maxLength))
                    if kept != typed { text = kept }
                }
                .textFieldStyle(.plain)
                .font(.system(size: 14 * scale, design: .monospaced))
                .frame(width: 90 * scale)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .inset()
                .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
                .autocorrectionDisabled()
                .accessibilityLabel(app.t("Text to read", "Texto a ler"))
            }
            .fixedSize()
        }
    }

    // MARK: - Uma leitura

    private func lane(_ title: String, code: String, steps: [GreedyStar.Step], at index: Int) -> some View {
        let state = steps[min(index, steps.count - 1)]
        return DemoPanel {
            PanelLabel(title)
            Text(code)
                .font(.system(size: 13 * scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
            FillWidth(limit: CGFloat(Self.maxLength + 1) * 40 * scale) { width in
                tape(state, side: min(width / CGFloat(max(text.count + 1, 5)), 40 * scale))
            }
            Text(verdict(state))
                .font(.system(size: 12 * scale, weight: .semibold))
                .foregroundStyle(state.kind == .match ? Theme.pass : state.kind == .fail ? Theme.fail : Theme.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(app.t("holds \(state.held) of \(text.count). ", "segura \(state.held) de \(text.count). ") + verdict(state))
    }

    private func tape(_ state: GreedyStar.Step, side: CGFloat) -> some View {
        let letters = Array(text)
        let tried = state.tried.map { (CGFloat($0) + 0.5) * side }
        let color = state.kind == .match ? Theme.pass : Theme.fail
        return VStack(alignment: .leading, spacing: 5 * scale) {
            HStack(spacing: 0) {
                ForEach(0...letters.count, id: \.self) { i in
                    let isHeld = i < state.held
                    let shape = RoundedRectangle(cornerRadius: Theme.chipRadius)
                    Text(i < letters.count ? String(letters[i]) : app.t("end", "fim"))
                        .font(.system(size: (i < letters.count ? 15 : 10) * scale, weight: .semibold, design: i < letters.count ? .monospaced : .default))
                        .foregroundStyle(i < letters.count ? Theme.text : Theme.secondary)
                        .frame(width: side - 4, height: 30 * scale)
                        .background(isHeld ? TokenPalette.op.opacity(0.18) : .clear, in: shape)
                        .overlay(shape.strokeBorder(i < letters.count ? (isHeld ? TokenPalette.op : Theme.edge) : .clear))
                        .overlay { if state.tried == i { shape.strokeBorder(color, lineWidth: 2.5).padding(-2) } }
                        .padding(2)
                }
            }
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Capsule().fill(TokenPalette.op).frame(width: max(CGFloat(state.held) * side - 6, 3), height: 4 * scale)
                        .frame(height: 14 * scale)
                    Text(app.t("the repetition holds \(state.held)", "a repetição segura \(state.held)"))
                        .font(.system(size: 11 * scale))
                        .foregroundStyle(TokenPalette.op)
                        .fixedSize()
                }
                .padding(.leading, 3)
                if let tried {
                    Image(systemName: state.kind == .match ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 14 * scale))
                        .foregroundStyle(color)
                        .position(x: tried, y: 7 * scale)
                }
            }
            .frame(width: CGFloat(letters.count + 1) * side, height: 32 * scale, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func verdict(_ state: GreedyStar.Step) -> String {
        switch state.kind {
        case .match: app.t("matches \(app.language.many(state.held + 1, "character", "characters", "caractere", "caracteres"))", "casa \(app.language.many(state.held + 1, "character", "characters", "caractere", "caracteres"))")
        case .fail: app.t("fails", "falha")
        default: app.t("reading…", "lendo…")
        }
    }

    // MARK: - A mensagem

    private func message(_ regex: [GreedyStar.Step], _ peg: [GreedyStar.Step], _ index: Int) -> String {
        let left = regex[min(index, regex.count - 1)], right = peg[min(index, peg.count - 1)]
        if left == right { return app.t("In both: ", "Nas duas: ") + describe(left) }
        let ended = index >= peg.count
        return "<b>Regex</b>: " + describe(left) + " <b>PEG</b>: " + (ended ? app.t("already failed, with \(app.language.many(right.held, "character", "characters", "caractere", "caracteres")) it won't give back.", "já falhou, com \(app.language.many(right.held, "character", "characters", "caractere", "caracteres")) que não devolve.") : describe(right))
    }

    private func describe(_ state: GreedyStar.Step) -> String {
        let seen = { (i: Int) in i < text.count ? "<code>\(Array(text)[i])</code>" : app.t("the end", "o fim") }
        switch state.kind {
        case .take: return app.t("the repetition takes all it can, \(app.language.many(state.held, "character", "characters", "caractere", "caracteres")).", "a repetição leva tudo o que pode, \(app.language.many(state.held, "character", "characters", "caractere", "caracteres")).")
        case .miss: return app.t("the last part finds \(seen(state.tried ?? 0)) and fails.", "a parte final encontra \(seen(state.tried ?? 0)) e falha.")
        case .giveBack: return app.t("the repetition gives one character back and holds \(state.held).", "a repetição devolve um caractere e fica com \(state.held).")
        case .match: return app.t("the last part matches \(seen(state.tried ?? 0)).", "a parte final casa \(seen(state.tried ?? 0)).")
        case .fail: return app.t("nothing is left to try, and the whole expression fails.", "não há mais o que tentar, e a expressão inteira falha.")
        }
    }
}
