import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Two transactions in `SERIALIZABLE`. The marks of what each one read stay in the table's margin,
/// and a write under a mark gives birth to the arrow from the reader to the writer.
struct RwDependenciesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var chosen = SerializationStory.Case.bothLeave
    @State private var indexed = false

    private static let sessions = ["A", "B"]

    var body: some View {
        let story = SerializationStory(chosen, indexed: indexed)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Case", "Caso"), selection: $chosen, options: [
                    (.bothLeave, lang.t("Both leave", "Os dois saem")), (.onlyOne, lang.t("Only B writes", "Só B escreve")), (.otherShifts, lang.t("Different shifts", "Turnos diferentes")),
                ])
                if chosen == .otherShifts { FigureCheck(lang.t("index on `turno`", "índice em `turno`"), isOn: $indexed) }
            }
            FigureSteps(notes: story.steps.indices.map { note(story, $0) }, pace: .milliseconds(2400)) { step in
                VStack(spacing: 10) {
                    ZStack {
                        ForEach(story.steps.indices, id: \.self) { i in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                SessionBadge(session: story.steps[i].session, side: 17)
                                FigureSQL(story.steps[i].sql, size: 11.5)
                            }
                            .opacity(i == step ? 1 : 0)
                            .accessibilityHidden(i != step)
                        }
                    }
                    .transaction { $0.animation = nil }
                    ring(story.moments[step])
                    table(story, step)
                }
            }
            .id("\(chosen.rawValue) \(indexed)")
        }
    }

    // MARK: The transactions and the arrows

    private func ring(_ moment: SerializationStory.Moment) -> some View {
        let s = scale.figureScale
        let size = CGSize(width: 330 * s, height: 84 * s), left = CGPoint(x: 42 * s, y: 36 * s), right = CGPoint(x: 288 * s, y: 36 * s)
        let danger = !moment.doomed.isEmpty
        return ZStack(alignment: .topLeading) {
            edge(moment, "A", "B", from: CGPoint(x: left.x + 18 * s, y: left.y - 9 * s), to: CGPoint(x: right.x - 18 * s, y: right.y - 9 * s), bend: -26 * s, danger)
            edge(moment, "B", "A", from: CGPoint(x: right.x - 18 * s, y: right.y + 9 * s), to: CGPoint(x: left.x + 18 * s, y: left.y + 9 * s), bend: 26 * s, danger)
            ForEach(Self.sessions, id: \.self) { session in
                let center = session == "A" ? left : right, state = state(session, moment)
                VStack(spacing: 3) {
                    SessionBadge(session: session, side: 34)
                        .overlay(Circle().strokeBorder(state.tint, lineWidth: 2.4).opacity(state.word.isEmpty ? 0 : 1).padding(-4))
                    Text(state.word.isEmpty ? " " : state.word)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(state.tint)
                        .fixedSize()
                        .padding(.top, 4)
                }
                .frame(width: 84 * s)
                .offset(x: center.x - 42 * s, y: center.y - 17 * s)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("Transaction \(session)", "Transação \(session)"))
                .accessibilityValue(state.word)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func edge(_ moment: SerializationStory.Moment, _ reader: String, _ writer: String, from: CGPoint, to: CGPoint, bend: CGFloat, _ danger: Bool) -> some View {
        let there = moment.edges.contains(.init(reader: reader, writer: writer)), tint = danger ? Theme.fail : Theme.warn
        let middle = CGPoint(x: (from.x + to.x) / 2, y: from.y + bend / 2)
        return ZStack(alignment: .topLeading) {
            CurvedArrow(from: from, to: to, bend: bend)
                .trim(from: 0, to: there ? 1 : 0)
                .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            Text("rw")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
                .padding(.horizontal, 5)
                .background(Theme.panel, in: .capsule)
                .fixedSize()
                .position(middle)
                .opacity(there ? 1 : 0)
        }
        .opacity(moment.failed.isEmpty ? 1 : 0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("rw arrow from \(reader) to \(writer)", "Seta rw de \(reader) para \(writer)"))
        .accessibilityHidden(!there)
    }

    private func state(_ session: String, _ moment: SerializationStory.Moment) -> (word: String, tint: Color) {
        if moment.failed.contains(session) { return ("40001", Theme.fail) }
        if moment.committed.contains(session) { return (lang.t("committed", "confirmou"), Theme.pass) }
        if moment.doomed.contains(session) { return (lang.t("pivot", "pivô"), Theme.fail) }
        return ("", .clear)
    }

    // MARK: The table and the marks

    private var rows: [(item: SerializationStory.Item?, text: String)] {
        guard chosen == .otherShifts else {
            return ["Alice", "Bob", "Caio"].map { (.row($0), $0) }
        }
        let shift = lang.t("shift", "turno")
        return [(.row("Alice 1"), "\(shift) 1, Alice"), (.row("Bob 1"), "\(shift) 1, Bob"), (nil, lang.t("996 rows", "996 linhas")),
                (.row("Alice 400"), "\(shift) 400, Alice"), (.row("Bob 400"), "\(shift) 400, Bob")]
    }

    private func table(_ story: SerializationStory, _ step: Int) -> some View {
        let s = scale.figureScale, moment = story.moments[step]
        return VStack(spacing: 6) {
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { i in row(rows[i].item, rows[i].text, moment) }
            }
            if chosen == .otherShifts {
                HStack(spacing: 6) {
                    ForEach(1...2, id: \.self) { leaf($0, moment) }
                }
                .opacity(indexed ? 1 : 0)
                .accessibilityHidden(!indexed)
            }
            HStack(alignment: .top) {
                caption("A", moment)
                Spacer(minLength: 8)
                caption("B", moment)
            }
        }
        .frame(width: 330 * s)
    }

    private func row(_ item: SerializationStory.Item?, _ text: String, _ moment: SerializationStory.Moment) -> some View {
        let s = scale.figureScale
        let writer = Self.sessions.first { session in item.map { moment.writes[session]?.contains($0) == true } ?? false }
        let tint = writer.map { LabTimeline.color(of: $0) }
        return HStack(spacing: 6) {
            mark("A", item, moment)
            HStack(spacing: 6) {
                Text(text)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: item == nil ? .regular : .medium))
                    .foregroundStyle(item == nil ? Theme.secondary : Theme.text)
                if writer != nil {
                    Image(systemName: "pencil").font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(tint ?? .clear)
                }
            }
            .fixedSize()
            .frame(maxWidth: .infinity)
            .frame(height: 24 * s)
            .background((tint ?? Theme.secondary).opacity(tint == nil ? 0.07 : 0.3), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            .padding(.vertical, 2)
            mark("B", item, moment)
        }
        .frame(height: 28 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityValue((Self.sessions.filter { marks($0, item, moment) }.map { lang.t("read by \($0)", "lida por \($0)") } + (writer.map { [lang.t("written by \($0)", "escrita por \($0)")] } ?? [])).joined(separator: ", "))
    }

    private func marks(_ session: String, _ item: SerializationStory.Item?, _ moment: SerializationStory.Moment) -> Bool {
        let reads = moment.reads[session] ?? []
        return reads.contains(.relation) || item.map(reads.contains) == true
    }

    /// The read mark in the margin: one per row, or a single band when the mark is the whole table.
    private func mark(_ session: String, _ item: SerializationStory.Item?, _ moment: SerializationStory.Moment) -> some View {
        let s = scale.figureScale, tint = LabTimeline.color(of: session), whole = moment.reads[session]?.contains(.relation) == true
        return ZStack {
            if marks(session, item, moment) {
                Rectangle().fill(tint.opacity(0.28))
                    .clipShape(.rect(cornerRadius: whole ? 0 : Theme.chipRadius))
                    .padding(.vertical, whole ? 0 : 2)
                if item != nil { Image(systemName: "eye").font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint) }
            }
        }
        .frame(width: 30 * s)
    }

    private func leaf(_ number: Int, _ moment: SerializationStory.Moment) -> some View {
        let reader = Self.sessions.first { moment.reads[$0]?.contains(.leaf(number)) == true }
        let tint = reader.map { LabTimeline.color(of: $0) } ?? Theme.secondary
        return HStack(spacing: 5) {
            if reader != nil { Image(systemName: "eye").foregroundStyle(tint).accessibilityLabel(lang.t("read by \(reader!)", "lida por \(reader!)")) }
            Text(lang.t("index leaf \(number)", "folha \(number) do índice")).foregroundStyle(Theme.text)
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
        .fixedSize()
        .frame(maxWidth: .infinity)
        .frame(height: 24 * scale.figureScale)
        .background(tint.opacity(reader == nil ? 0.07 : 0.28), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
    }

    private func caption(_ session: String, _ moment: SerializationStory.Moment) -> some View {
        let reads = moment.reads[session] ?? []
        let text = reads.isEmpty ? " " : reads.contains(.relation)
            ? lang.t("\(session) marked the whole table", "\(session) marcou a tabela inteira")
            : lang.t("\(session) marked 2 rows and a leaf", "\(session) marcou 2 linhas e uma folha")
        return Text(text)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(LabTimeline.color(of: session))
            .multilineTextAlignment(session == "A" ? .leading : .trailing)
    }

    // MARK: As notas

    private func note(_ story: SerializationStory, _ step: Int) -> String {
        let last = step == story.steps.count - 1
        if last {
            switch chosen {
            case .bothLeave: return lang.t("B has an arrow in and an arrow out, and A has committed. B falls at the `COMMIT`, and the rule holds.",
                                           "B tem uma seta entrando e uma saindo, e A já confirmou. B cai no `COMMIT`, e a regra se mantém.")
            case .onlyOne: return lang.t("A single arrow closes no cycle: it is as if A had run whole before B. Both commit.",
                                         "Uma seta só não fecha ciclo: é como se A tivesse rodado inteira antes de B. As duas confirmam.")
            case .otherShifts: return indexed
                ? lang.t("No arrow, and both commit. The index did more than speed up the query: it made the marks small.",
                         "Nenhuma seta, e as duas confirmam. O índice não só acelerou a consulta: deixou as marcas pequenas.")
                : lang.t("B falls with nothing wrong: shift 1 has nothing to do with 400. PostgreSQL does not prove an error, only that there could be one.",
                         "B cai sem nada de errado: o turno 1 não tem a ver com o 400. O PostgreSQL não prova o erro, só que ele poderia existir.")
            }
        }
        switch (chosen, step) {
        case (.otherShifts, 0):
            return indexed
                ? lang.t("A looks up shift 1 through the index. It marks the 2 rows it read and the index leaf it went through.", "A procura o turno 1 pelo índice. Marca as 2 linhas que leu e a folha do índice por onde passou.")
                : lang.t("A looks for shift 1 without an index. The Seq Scan goes through 1,000 rows, and the mark is the whole table.", "A procura o turno 1 sem índice. O Seq Scan passa por 1.000 linhas, e a marca é a tabela inteira.")
        case (.otherShifts, 1):
            return indexed
                ? lang.t("B looks up shift 400: other rows, another leaf. The marks do not touch.", "B procura o turno 400: outras linhas, outra folha. As marcas não se encostam.")
                : lang.t("B looks for shift 400, and also marks everything. The marks block nobody.", "B procura o turno 400, e também marca tudo. As marcas não bloqueiam ninguém.")
        case (.otherShifts, 2):
            return indexed
                ? lang.t("A leaves shift 1. The row is outside B's marks: no arrow.", "A sai do turno 1. A linha está fora das marcas de B: nenhuma seta.")
                : lang.t("A leaves shift 1. The row is under B's mark, and an arrow goes from the reader, B, to the writer, A.", "A sai do turno 1. A linha está sob a marca de B, e nasce uma seta do leitor, B, para o escritor, A.")
        case (.otherShifts, 3):
            return indexed
                ? lang.t("B leaves shift 400. Outside A's marks too.", "B sai do turno 400. Também fora das marcas de A.")
                : lang.t("B leaves shift 400, under A's mark. Now there is one arrow each way.", "B sai do turno 400, sob a marca de A. Agora há uma seta para cada lado.")
        case (.otherShifts, _):
            return indexed ? lang.t("A commits.", "A confirma.") : lang.t("A commits. B has an arrow in and an arrow out: it is the **pivot**.", "A confirma. B tem uma seta entrando e uma saindo: é o **pivô**.")
        case (_, 0): return lang.t("A counts who is on call and marks what it read. The mark blocks nobody; it only records.", "A conta quem está de plantão e marca o que leu. A marca não bloqueia ninguém, só anota.")
        case (_, 1): return lang.t("B counts too, and leaves its mark.", "B também conta, e deixa a marca dela.")
        case (.onlyOne, 2): return lang.t("B writes a row A read. An arrow goes from the reader, A, to the writer, B: A did not see this write, so it \"came before\" B.",
                                          "B escreve numa linha que A leu. Nasce uma seta do leitor, A, para o escritor, B: A não viu essa escrita, então \"veio antes\" de B.")
        case (.onlyOne, _): return lang.t("A commits. It wrote nothing, and no arrow reaches it.", "A confirma. Ela não escreveu nada, e nenhuma seta chega nela.")
        case (_, 2): return lang.t("A writes Alice's row, which B read. An arrow goes from the reader, B, to the writer, A: B did not see this write, so it \"came before\" A.",
                                   "A escreve na linha da Alice, que B leu. Nasce uma seta do leitor, B, para o escritor, A: B não viu essa escrita, então \"veio antes\" de A.")
        case (_, 3): return lang.t("B writes Bob's row, which A read: now A \"came before\" B too. The two cannot be true at once.",
                                   "B escreve na linha do Bob, que A leu: agora A também \"veio antes\" de B. As duas coisas não podem ser verdade.")
        default: return lang.t("A commits. B has an arrow in and an arrow out: it is the **pivot**, and it is marked to fall.",
                               "A confirma. B tem uma seta entrando e uma saindo: é o **pivô**, e está marcada para cair.")
        }
    }
}

/// An arc-shaped arrow between two points, with the head at the end.
struct CurvedArrow: Shape {
    let from: CGPoint
    let to: CGPoint
    let bend: CGFloat

    func path(in rect: CGRect) -> Path {
        let control = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2 + bend)
        let angle = atan2(to.y - control.y, to.x - control.x)
        return Path { path in
            path.move(to: from)
            path.addQuadCurve(to: to, control: control)
            for side in [-1.0, 1.0] {
                path.move(to: to)
                path.addLine(to: CGPoint(x: to.x - 8 * cos(angle + side * 0.5), y: to.y - 8 * sin(angle + side * 0.5)))
            }
        }
    }
}
