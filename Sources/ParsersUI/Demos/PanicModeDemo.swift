import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Até onde jogar fora": o modo pânico token por token. O aluno escolhe os símbolos em que o
/// parser pode recomeçar, e a fila mostra o que foi lido, o que deu erro e o que se perdeu.
struct PanicModeDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var source = "let a = 1 + let b = 2; print a b; print b;"
    @State private var sync = Set(PanicModeTrace.candidates)
    @State private var step = 0
    @State private var traces = BoundedCache<String, PanicModeTrace>(capacity: 12)

    private static let maxLength = 60

    var body: some View {
        let trace = traces.value(for: "\(source) \(sync.sorted()) \(app.language)") {
            PanicModeTrace(source, sync: sync, language: app.language)
        }
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: Binding(get: { source }, set: { source = String($0.prefix(Self.maxLength)) }))
            examples
            syncSet
            TraceSteps(step: $step, messages: trace.steps.map(\.message), kind: { kind(trace.steps[$0]) }) { step in
                VStack(alignment: .leading, spacing: 14) {
                    strip(trace, step)
                    TraceLegend(entries: [
                        (app.t("in a good statement", "numa instrução boa"), Theme.pass, false),
                        (app.t("read, but the statement was lost", "lido, mas a instrução se perdeu"), TokenPalette.number, false),
                        (app.t("error found here", "erro achado aqui"), Theme.fail, false),
                        (app.t("thrown away", "jogado fora"), Theme.secondary, true),
                    ])
                    totals(trace, step)
                }
            }
        }
        .onChange(of: source) { step = 0 }
        .onChange(of: sync) { step = 0 }
    }

    private func kind(_ step: PanicModeTrace.Step) -> StepKind {
        switch step.kind {
        case .error: .error
        case .done: step.errors == 0 ? .accept : .other
        default: .other
        }
    }

    private var examples: some View {
        FlowLayout(spacing: 8, centered: true) {
            LabelText(app.t("example", "exemplo"), tracking: 1)
            ForEach([
                (app.t("a missing ;", "falta um ;"), "let a = 1 + let b = 2; print a b; print b;"),
                (app.t("a missing )", "falta um )"), "let x = (1 + 2; print x;"),
                (app.t("no error", "sem erro"), "let x = 1; print x + 2;"),
            ], id: \.0) { name, text in
                Button(name) { source = text }.buttonStyle(ChipStyle(selected: source == text))
            }
        }
    }

    // MARK: - O conjunto de sincronização

    private var syncSet: some View {
        FlowLayout(spacing: 8, centered: true) {
            LabelText(app.t("start over at", "recomeçar em"), tracking: 1)
            ForEach(PanicModeTrace.candidates, id: \.self) { symbol in
                let isOn = sync.contains(symbol)
                Button {
                    if isOn { sync.remove(symbol) } else { sync.insert(symbol) }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle").accessibilityHidden(true)
                        Text(symbol).fontWeight(.bold)
                    }
                }
                .buttonStyle(ChipStyle(selected: isOn))
                .accessibilityLabel(symbol)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // MARK: - A fila

    private func strip(_ trace: PanicModeTrace, _ step: Int) -> some View {
        let now = trace.steps[step]
        return FlowLayout(spacing: 7 * scale) {
            ForEach(trace.tokens.indices, id: \.self) { i in
                chip(
                    trace.tokens[i], now.fates[i], isGood: trace.statements.prefix(now.good).contains { $0.range.contains(i) },
                    isError: trace.errors.prefix(now.errors).contains(trace.tokens[i].start), isNext: i == now.position
                )
            }
            Text(app.t("end", "fim"))
                .font(.system(size: 11 * scale))
                .foregroundStyle(Theme.secondary)
                .frame(height: 30 * scale)
                .padding(.horizontal, 4)
                .overlay(alignment: .bottom) { if now.position == trace.tokens.count { marker } }
        }
    }

    private var marker: some View {
        Image(systemName: "arrowtriangle.up.fill")
            .font(.system(size: 9 * scale))
            .foregroundStyle(Theme.link)
            .offset(y: 10 * scale)
            .accessibilityHidden(true)
    }

    private func chip(_ token: PanicModeTrace.Token, _ fate: PanicModeTrace.Fate, isGood: Bool, isError: Bool, isNext: Bool) -> some View {
        let color: Color = switch fate {
        case .waiting: Theme.figureLine.opacity(0.6)
        case .read: isGood ? Theme.pass : TokenPalette.number
        case .wrong: Theme.fail
        case .discarded: Theme.secondary
        }
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(token.text)
            .font(.system(size: 14 * scale, weight: .semibold, design: .monospaced))
            .strikethrough(fate == .discarded, color: Theme.fail)
            .foregroundStyle(fate == .wrong ? Theme.fail : fate == .discarded ? Theme.secondary : Theme.text)
            .padding(.horizontal, 9)
            .frame(height: 30 * scale)
            .background(color.opacity(fate == .waiting ? 0.05 : fate == .wrong ? 0.3 : fate == .read ? 0.16 : 0.04), in: shape)
            .overlay(shape.strokeBorder(color.opacity(0.8), style: StrokeStyle(lineWidth: fate == .wrong ? 2 : 1, dash: fate == .discarded ? [3, 3] : [])))
            .overlay(alignment: .topTrailing) {
                if isError {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 12 * scale)).foregroundStyle(Theme.node, Theme.fail).offset(x: 5, y: -5)
                }
            }
            .overlay(alignment: .bottom) { if isNext { marker } }
            .padding(.bottom, 8 * scale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(token.text)
            .accessibilityValue(spoken(fate, isGood: isGood) + (isError ? app.t(", error here", ", erro aqui") : ""))
    }

    private func spoken(_ fate: PanicModeTrace.Fate, isGood: Bool) -> String {
        switch fate {
        case .waiting: app.t("not read yet", "ainda não lido")
        case .read: isGood ? app.t("in a good statement", "numa instrução boa") : app.t("read, statement lost", "lido, instrução perdida")
        case .wrong: app.t("not accepted", "não aceito")
        case .discarded: app.t("thrown away", "jogado fora")
        }
    }

    // MARK: - O saldo

    private func totals(_ trace: PanicModeTrace, _ step: Int) -> some View {
        let now = trace.steps[step]
        let missing = now.kind == .done ? trace.undeclared : []
        return VStack(alignment: .leading, spacing: 8) {
            FlowLayout(spacing: 28) {
                TraceCounter(app.t("errors reported", "erros anotados"), one: app.t("error reported", "erro anotado"), now.errors, color: now.errors > 0 ? Theme.fail : Theme.text)
                TraceCounter(app.t("good statements", "instruções boas"), one: app.t("good statement", "instrução boa"), now.good, color: Theme.pass)
                TraceCounter(app.t("tokens thrown away", "tokens jogados fora"), one: app.t("token thrown away", "token jogado fora"), now.fates.count { $0 == .discarded })
            }
            Text(missing.isEmpty ? " " : app.t(
                "The next stage will complain about \(missing.joined(separator: ", ")), used but never declared: the declaration was thrown away or never read.",
                "A etapa seguinte vai reclamar de \(missing.joined(separator: ", ")), usado sem declaração: ela foi jogada fora ou nunca foi lida."
            ))
            .font(.system(size: 12.5 * scale, weight: .medium))
            .foregroundStyle(Theme.fail)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: (room < 560 ? 48 : 32) * scale, alignment: .topLeading)
            .accessibilityHidden(missing.isEmpty)
        }
    }
}
