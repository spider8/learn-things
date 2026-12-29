import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// O plano na vertical: os pedidos descem, as linhas sobem uma a uma, e a sétima não tem como ser dividida.
struct PullFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var sorted = false
    @State private var limit = 6

    var body: some View {
        let story = PullStory(sorted: sorted, limit: limit)
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                FigurePicker(label: lang.t("Plan", "Plano"), selection: $sorted, options: [(false, "Limit → Seq Scan"), (true, "Limit → Sort → Seq Scan")])
                Stepper(value: $limit, in: 1...PullStory.stock.count) {
                    FigureSQL("SELECT id, 100 / estoque FROM produtos\(sorted ? " ORDER BY preco" : "") LIMIT \(limit)")
                }
                .controlSize(.small)
                .accessibilityLabel("LIMIT")
                .accessibilityValue("\(limit)")
            }
            FigureSteps(notes: story.moments.map { note($0, story) }, pace: .milliseconds(1300)) { step in
                let moment = story.moments[step]
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 0) {
                        result(moment, story)
                        ForEach(story.nodes, id: \.self) { node in
                            arrows(moment, node, story)
                            box(node, moment, story)
                        }
                    }
                    .frame(maxWidth: 270 * scale.figureScale)
                    rows(moment)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .id(limit * 2 + (sorted ? 1 : 0))
        }
    }

    // MARK: os nós

    private func result(_ moment: PullStory.Moment, _ story: PullStory) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle(lang.t("Client", "Cliente"), color: Theme.secondary)
            FlowLayout(spacing: 4) {
                if moment.sent == 0 { FigureNote(broken(moment) ? lang.t("no row, only the error", "nenhuma linha, só o erro") : lang.t("no row yet", "nenhuma linha ainda")) }
                ForEach(0..<moment.sent, id: \.self) { i in
                    chip("\(100 / PullStory.stock[i])", tint: broken(moment) ? Theme.fail : Theme.pass, hollow: broken(moment)).transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(minHeight: 24 * scale.figureScale, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, minHeight: 78 * scale.figureScale, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Rows at the client", "Linhas no cliente"))
        .accessibilityValue("\(moment.sent)")
    }

    private func box(_ node: PullStory.Node, _ moment: PullStory.Moment, _ story: PullStory) -> some View {
        let asked = moment.asked.contains(node), failing = broken(moment) && node == .scan, calls = moment.calls[node] ?? 0
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous), tint = failing ? Theme.fail : accent
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                FigureTitle(name(node, story), mono: true).fixedSize()
                Spacer(minLength: 4)
                Text(lang.t("asked ×\(calls)", "pedidos: \(calls)"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4).monospacedDigit())
                    .foregroundStyle(asked ? tint : Theme.secondary)
                    .contentTransition(.numericText())
                    .fixedSize()
            }
            FigureNote(detail(node, moment, story), color: failing ? Theme.fail : Theme.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(asked || failing ? 0.14 : 0), in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(asked || failing ? tint : Theme.hairline, lineWidth: asked || failing ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private func name(_ node: PullStory.Node, _ story: PullStory) -> String {
        switch node {
        case .limit: "Limit \(story.limit)"
        case .sort: "Sort preco"
        case .scan: "Seq Scan"
        }
    }

    private func detail(_ node: PullStory.Node, _ moment: PullStory.Moment, _ story: PullStory) -> String {
        switch node {
        case .limit: lang.t("passed on \(moment.sent) of \(story.limit)", "entregou \(moment.sent) de \(story.limit)")
        case .sort: lang.t("received \(moment.held) of \(PullStory.table)", "recebeu \(moment.held) de \(PullStory.table)")
        case .scan: broken(moment) ? "100 / 0: `22012`" : lang.t("reads and calculates `100 / estoque`", "lê e calcula `100 / estoque`")
        }
    }

    /// O pedido que desce e a linha que sobe por cima deste nó.
    private func arrows(_ moment: PullStory.Moment, _ node: PullStory.Node, _ story: PullStory) -> some View {
        let down = moment.asked.contains(node)
        let up = switch moment.phase {
        case .row: node == .scan || !story.sorted
        default: false
        }
        return HStack(spacing: 10) {
            Image(systemName: "arrow.down").foregroundStyle(down ? accent : Theme.tertiary.opacity(0.5))
            Image(systemName: "arrow.up").foregroundStyle(up ? Theme.pass : Theme.tertiary.opacity(0.5))
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .bold))
        .frame(height: 22 * scale.figureScale)
        .accessibilityHidden(true)
    }

    // MARK: a tabela

    private func rows(_ moment: PullStory.Moment) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle("produtos", mono: true)
            HStack(spacing: 6) {
                cell("id", header: true).frame(width: 22 * scale.figureScale)
                cell("estoque", header: true)
            }
            ForEach(PullStory.stock.indices, id: \.self) { i in
                let read = i < moment.read, now = i == moment.read - 1 && moment.phase != .satisfied, bad = read && PullStory.stock[i] == 0
                HStack(spacing: 6) {
                    cell("\(i + 1)").frame(width: 22 * scale.figureScale)
                    chip("\(PullStory.stock[i])", tint: bad ? Theme.fail : TokenPalette.identifier, strong: now, hollow: !read)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("Row \(i + 1), estoque \(PullStory.stock[i])", "Linha \(i + 1), estoque \(PullStory.stock[i])"))
                .accessibilityValue(read ? lang.t("read", "lida") : lang.t("not read", "não lida"))
            }
            FigureNote(lang.t("and \(PullStory.table - PullStory.stock.count) more", "e mais \(PullStory.table - PullStory.stock.count)"))
        }
        .padding(10)
        .background(Theme.fill, in: shape)
        .fixedSize()
    }

    private func cell(_ text: String, header: Bool = false) -> some View {
        Text(text)
            .font(Theme.scaled(header ? 10.5 : 12, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            .fixedSize()
    }

    private func chip(_ text: String, tint: Color, strong: Bool = false, hollow: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(hollow ? Theme.secondary : Theme.text)
            .fixedSize()
            .frame(minWidth: 30 * scale.figureScale)
            .padding(.vertical, 2)
            .padding(.horizontal, 3)
            .background(tint.opacity(hollow ? 0 : strong ? 0.4 : 0.18), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(hollow ? 0.35 : 0.8), style: StrokeStyle(lineWidth: strong ? 2 : 1, dash: hollow ? [3, 3] : [])))
    }

    private func broken(_ moment: PullStory.Moment) -> Bool { if case .failed = moment.phase { true } else { false } }

    // MARK: textos

    private func note(_ moment: PullStory.Moment, _ story: PullStory) -> String {
        switch moment.phase {
        case .start:
            lang.t("Nothing has been read. The plan only starts working when someone asks for a row at the top.",
                   "Nada foi lido. O plano só começa a trabalhar quando alguém pede uma linha lá em cima.")
        case .row(1) where story.sorted:
            lang.t("`Limit` asks for one row. To know which is the first one, `Sort` needs all of them, and it starts asking.",
                   "O `Limit` pede uma linha. Para saber qual é a primeira, o `Sort` precisa de todas, e começa a pedir.")
        case .row(let row) where story.sorted:
            lang.t("`Sort` asks again and receives row \(row). `Limit` is still waiting for the first one.",
                   "O `Sort` pede de novo e recebe a linha \(row). O `Limit` ainda espera a primeira.")
        case .row(let row):
            lang.t("One request goes down, row \(row) comes up and goes on to the client.",
                   "Desce um pedido, sobe a linha \(row), que segue para o cliente.")
        case .satisfied:
            lang.t("`Limit` has its \(story.limit == 1 ? "row" : "\(story.limit) rows") and says it is over, without asking anyone. Row \(story.limit + 1) stays unread.",
                   "O `Limit` já tem \(story.limit == 1 ? "a sua linha" : "as suas \(story.limit) linhas") e diz que acabou, sem pedir a ninguém. A linha \(story.limit + 1) fica sem ser lida.")
        case .failed(let row) where story.sorted:
            lang.t("Row \(row) has `estoque` 0, and `Sort` had to go through it. The error comes with any `LIMIT`, even 1.",
                   "A linha \(row) tem `estoque` 0, e o `Sort` tinha de passar por ela. O erro vem com qualquer `LIMIT`, até 1.")
        case .failed(let row):
            lang.t("Row \(row) has `estoque` 0, and the division brings the command down. \(row == 2 ? "The row that had already come out doesn't" : "The \(row - 1) rows that had already come out don't") count: the client gets an error.",
                   "A linha \(row) tem `estoque` 0, e a divisão derruba o comando. \(row == 2 ? "A linha que já tinha saído não vale" : "As \(row - 1) linhas que já tinham saído não valem"): o cliente fica com um erro.")
        }
    }
}
