import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The same two sessions at three levels. What changes is how long the snapshot each command reads
/// stays valid, and the anomaly table fills in with what the learner has already seen happen.
struct AnomalyByLevelFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var anomaly = AnomalyStory.Anomaly.changingRead
    @State private var level = IsolationLevel.readCommitted
    @State private var seen: [AnomalyStory.Anomaly: Set<IsolationLevel>] = [:]

    private static let levels = IsolationLevel.allCases

    var body: some View {
        let story = AnomalyStory(anomaly, at: level)
        VStack(spacing: 14) {
            matrix
            FigureSteps(notes: story.steps.indices.map { note(story, $0) }, pace: .milliseconds(2400)) { step in
                VStack(spacing: 12) {
                    photos(story, step)
                    timeline(story, step)
                }
                .onChange(of: step, initial: true) {
                    if step == story.steps.count - 1 { seen[anomaly, default: []].insert(level) }
                }
            }
            .id("\(anomaly.rawValue) \(level.rawValue)")
        }
    }

    // MARK: The matrix

    private func name(_ anomaly: AnomalyStory.Anomaly) -> String {
        switch anomaly {
        case .changingRead: "non-repeatable read"
        case .phantom: "phantom"
        case .readSkew: "read skew"
        case .lostUpdate: "lost update"
        case .writeSkew: "write skew"
        }
    }

    private var matrix: some View {
        let s = scale.figureScale
        return Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow(alignment: .bottom) {
                Color.clear.frame(width: 1, height: 1)
                ForEach(Self.levels, id: \.self) { item in
                    Text(item.rawValue.replacingOccurrences(of: " ", with: "\n"))
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: item == level ? .bold : .medium))
                        .foregroundStyle(item == level ? Theme.text : Theme.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize()
                }
            }
            ForEach(AnomalyStory.Anomaly.allCases, id: \.self) { row in
                GridRow {
                    Text(name(row))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: row == anomaly ? .semibold : .regular))
                        .foregroundStyle(row == anomaly ? Theme.text : Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Self.levels, id: \.self) { cell(row, $0) }
                }
            }
        }
        .frame(maxWidth: 440 * s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(lang.t("Anomalies by level", "Anomalias por nível"))
    }

    private func cell(_ row: AnomalyStory.Anomaly, _ column: IsolationLevel) -> some View {
        let s = scale.figureScale, chosen = row == anomaly && column == level
        let found = seen[row]?.contains(column) == true ? AnomalyStory(row, at: column).verdict : nil
        let (word, tint): (String, Color) = switch found {
        case nil: ("?", Theme.secondary)
        case .happens: (lang.t("happens", "acontece"), Theme.fail)
        case .prevented: (lang.t("does not", "não ocorre"), Theme.pass)
        case .refused: ("40001", Theme.warn)
        }
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Button {
            anomaly = row
            level = column
        } label: {
            Text(word)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .fixedSize()
                .frame(minWidth: 66 * s, maxWidth: 104 * s, minHeight: 24 * s)
                .background(tint.opacity(found == nil ? 0.06 : 0.14), in: shape)
                .overlay(shape.strokeBorder(chosen ? Theme.text : Theme.hairline, lineWidth: chosen ? 1.6 : 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name(row)), \(column.rawValue)")
        .accessibilityValue(found == nil ? lang.t("not seen yet", "ainda não vista") : word)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    // MARK: What each one sees

    private func photos(_ story: AnomalyStory, _ step: Int) -> some View {
        let moment = story.moments[step]
        return VStack(alignment: .leading, spacing: 4) {
            shelf(lang.t("committed", "confirmado"), moment.table, tint: Theme.secondary, session: nil, story)
            shelf(lang.t("A's picture", "foto de A"), photo("A", story, step), tint: LabTimeline.color(of: "A"), session: "A", story)
            if story.bothRead {
                shelf(lang.t("B's picture", "foto de B"), photo("B", story, step), tint: LabTimeline.color(of: "B"), session: "B", story)
            }
        }
    }

    /// The snapshot in effect at the step; `nil` between one command and another in `READ COMMITTED`.
    private func photo(_ session: String, _ story: AnomalyStory, _ step: Int) -> [AnomalyStory.Row]? {
        guard let band = story.bands(of: session).first(where: { $0.contains(step) }) else { return nil }
        return story.moments[...step].last { $0.taken[session] == band.lowerBound }?.photos[session]
    }

    private func shelf(_ title: String, _ rows: [AnomalyStory.Row]?, tint: Color, session: String?, _ story: AnomalyStory) -> some View {
        let s = scale.figureScale, slots = story.anomaly == .phantom ? 3 : story.start.count
        return HStack(spacing: 8) {
            Text(title)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
                .foregroundStyle(tint)
                .fixedSize()
                .frame(width: 70 * s, alignment: .trailing)
            ForEach(0..<slots, id: \.self) { i in
                let row = rows.flatMap { i < $0.count ? $0[i] : nil }
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                HStack(spacing: 5) {
                    if let row {
                        Text(row.name).foregroundStyle(Theme.secondary)
                        Text(value(row, story)).fontWeight(.semibold).foregroundStyle(Theme.text).contentTransition(.numericText())
                    }
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                .fixedSize()
                .frame(width: 82 * s, height: 24 * s)
                .background(tint.opacity(row == nil ? 0 : 0.13), in: shape)
                .overlay(shape.strokeBorder(row == nil ? Theme.hairline : tint.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: row == nil ? [3, 3] : [])))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(rows.map { $0.map { "\($0.name) \(value($0, story))" }.joined(separator: ", ") } ?? lang.t("none", "nenhuma"))
    }

    private func value(_ row: AnomalyStory.Row, _ story: AnomalyStory) -> String {
        story.anomaly == .writeSkew ? (row.value == 1 ? lang.t("on", "sim") : lang.t("off", "não")) : lang.number(row.value)
    }

    // MARK: The timeline

    private func timeline(_ story: AnomalyStory, _ step: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(story.steps.indices, id: \.self) { index in
                line(story, index, at: step)
                    .opacity(index <= step ? 1 : 0)
                    .accessibilityHidden(index > step)
            }
        }
        .frame(maxWidth: 560 * scale.figureScale, alignment: .leading)
    }

    private func line(_ story: AnomalyStory, _ index: Int, at step: Int) -> some View {
        let item = story.steps[index], outcome = story.moments[step].outcomes.indices.contains(index) ? story.moments[step].outcomes[index] : .done
        return HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(["A", "B"], id: \.self) { session in
                    PhotoBand(session: session, range: story.bands(of: session).first { $0.contains(index) }, index: index, step: step, acts: session == item.session)
                }
            }
            FigureSQL(item.sql, size: 11.5).padding(.vertical, 6)
            Spacer(minLength: 6)
            ending(outcome)
        }
        .frame(minHeight: 28 * scale.figureScale)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(lang.t("Session \(item.session)", "Sessão \(item.session)") + ", \(item.sql)")
    }

    @ViewBuilder private func ending(_ outcome: AnomalyStory.Outcome) -> some View {
        let font = Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)
        switch outcome {
        case .value(let value): Text(value).font(font).foregroundStyle(Theme.text).fixedSize()
        case .done: Image(systemName: "checkmark").accessibilityRemoveTraits(.isSelected).font(font).foregroundStyle(Theme.secondary).accessibilityLabel(lang.t("done", "feito"))
        case .waits:
            HStack(spacing: 4) {
                Image(systemName: "hourglass")
                Text(lang.t("waits", "espera"))
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.warn).fixedSize()
        case .failed: Text("40001").font(font).foregroundStyle(Theme.fail).fixedSize()
        }
    }

    // MARK: As notas

    private func note(_ story: AnomalyStory, _ step: Int) -> String {
        let single = level != .readCommitted
        switch (anomaly, step) {
        case (.changingRead, 0):
            return single
                ? lang.t("A's first command takes the picture, and it lasts until the `COMMIT`. A reads 1,000.", "O primeiro comando de A tira a foto, e ela vale até o `COMMIT`. A lê 1.000.")
                : lang.t("A reads 1,000. The picture belongs to this command and ends with it.", "A lê 1.000. A foto é deste comando e acaba com ele.")
        case (.changingRead, 1): return lang.t("B zeroes the balance, without committing.", "B zera o saldo, sem confirmar.")
        case (.changingRead, 2):
            return single
                ? lang.t("Same picture, 1,000. Not even a new one would have B's 0: what was not committed nobody sees, at any level.",
                         "Mesma foto, 1.000. Nem uma foto nova teria o 0 de B: o que não foi confirmado ninguém vê, em nível nenhum.")
                : lang.t("A new picture, and A still reads 1,000: what was not committed enters no picture. There is no *dirty read* here, at any level.",
                         "Foto nova, e A ainda lê 1.000: o que não foi confirmado não entra em foto nenhuma. Não existe *dirty read* aqui, em nível nenhum.")
        case (.changingRead, 3): return lang.t("B commits. In the database, Ana now has 0.", "B confirma. No banco, a Ana agora tem 0.")
        case (.changingRead, 4):
            return single
                ? lang.t("A reads 1,000 again. The picture is the one from its first command.", "A lê 1.000 de novo. A foto é a do primeiro comando.")
                : lang.t("The same query, in the same transaction, now gives 0: the picture is another one.", "A mesma consulta, na mesma transação, agora dá 0: a foto é outra.")
        case (.changingRead, _):
            return single
                ? lang.t("The three reads agree. The price: A worked with a balance that was no longer the one in the database.",
                         "As três leituras concordam. O preço: A trabalhou com um saldo que já não era o do banco.")
                : lang.t("**Non-repeatable read**: the question was the same, and the answer changed halfway through the transaction.",
                         "**Non-repeatable read**: a pergunta foi a mesma, e a resposta mudou no meio da transação.")
        case (.phantom, 0): return lang.t("A counts the accounts and adds them up: 2, and 1,500 in all.", "A conta as contas e soma os saldos: 2, e 1.500 no total.")
        case (.phantom, 1): return lang.t("B inserts Carla's account, already committed.", "B insere a conta da Carla, já confirmada.")
        case (.phantom, 2):
            return single
                ? lang.t("A counts again in the same picture, where Carla does not exist.", "A conta de novo na mesma foto, em que a Carla não existe.")
                : lang.t("A counts again in a new picture, and now there are 3.", "A conta de novo numa foto nova, e agora são 3.")
        case (.phantom, _):
            return single
                ? lang.t("No **phantom**. The standard allows it in `REPEATABLE READ`; with one picture for the whole transaction, PostgreSQL has no way to show it.",
                         "Sem **phantom**. O padrão deixa acontecer em `REPEATABLE READ`; com uma foto para a transação toda, o PostgreSQL não tem como mostrar.")
                : lang.t("**Phantom**: no row changed, but one entered the answer.", "**Phantom**: nenhuma linha mudou, mas entrou uma na resposta.")
        case (.readSkew, 0): return lang.t("A report adds the balances one at a time. Ana: 100.", "Um relatório soma os saldos, um por vez. Ana: 100.")
        case (.readSkew, 1): return lang.t("B transfers 50 from Ana to Bruno. It takes from one…", "B transfere 50 da Ana para o Bruno. Tira de uma…")
        case (.readSkew, 2): return lang.t("…and puts in the other. B's transaction is correct.", "…e põe no outro. A transação de B está correta.")
        case (.readSkew, 3): return lang.t("B commits. Before and after, the bank has 200.", "B confirma. Antes e depois, o banco tem 200.")
        case (.readSkew, 4):
            return single
                ? lang.t("Bruno: 100, in the same picture as Ana.", "Bruno: 100, na mesma foto da Ana.")
                : lang.t("Bruno: 150. Ana was read before the transfer, and Bruno after it.", "Bruno: 150. A Ana foi lida antes da transferência, e o Bruno, depois.")
        case (.readSkew, _):
            return single
                ? lang.t("100 + 100 = 200. The two reads are from the same instant, and the total is right.", "100 + 100 = 200. As duas leituras são do mesmo instante, e a conta fecha.")
                : lang.t("**Read skew**: 100 + 150 = 250, a total that never existed.", "**Read skew**: 100 + 150 = 250, um total que nunca existiu.")
        case (.lostUpdate, 0): return lang.t("A reads 100, to deposit 50.", "A lê 100, para depositar 50.")
        case (.lostUpdate, 1): return lang.t("B reads 100, to withdraw 20.", "B lê 100, para sacar 20.")
        case (.lostUpdate, 2): return lang.t("A writes 150, which it worked out in the application.", "A grava 150, a conta que fez na aplicação.")
        case (.lostUpdate, 3):
            return lang.t("B wants to write 80, worked out from the 100. The row is locked by A, and B waits. So far the three levels are the same.",
                          "B quer gravar 80, a conta que fez com os 100. A linha está travada por A, e B espera. Até aqui os três níveis são iguais.")
        case (.lostUpdate, 4):
            return single
                ? lang.t("A commits. The row changed after B's picture, and B's `UPDATE` fails with `40001`.", "A confirma. A linha mudou depois da foto de B, e o `UPDATE` de B cai com `40001`.")
                : lang.t("A commits, and B goes on: it writes 80 on top of the 150.", "A confirma, e B segue: grava 80 por cima dos 150.")
        case (.lostUpdate, _):
            return single
                ? lang.t("B undoes everything and starts again from `BEGIN`: it reads 150 and writes 130. The error is the warning that was missing.",
                         "B desfaz tudo e recomeça do `BEGIN`: lê 150 e grava 130. O erro é o aviso que faltava.")
                : lang.t("**Lost update**: the 50 deposited are gone, and nobody got an error.", "**Lost update**: os 50 depositados sumiram, e ninguém recebeu erro.")
        case (.writeSkew, 0): return lang.t("Alice checks who is on call: 2 doctors. She can leave.", "Alice confere o plantão: 2 médicos. Dá para sair.")
        case (.writeSkew, 1): return lang.t("Bob checks too, and also sees 2.", "Bob também confere, e também vê 2.")
        case (.writeSkew, 2): return lang.t("Alice leaves.", "Alice sai.")
        case (.writeSkew, 3): return lang.t("Bob leaves. It is another row, so nobody waits.", "Bob sai. É outra linha, então ninguém espera.")
        case (.writeSkew, 4): return lang.t("A commits. Bob is still on call, and the rule holds.", "A confirma. O Bob ainda está de plantão, e a regra vale.")
        case (.writeSkew, _):
            return switch story.verdict {
            case .refused: lang.t("B fails with `40001`. Each one read what the other wrote, and no serial order gives this. Bob tries again, sees 1 and stays.",
                                  "B cai com `40001`. Cada um leu o que o outro escreveu, e nenhuma ordem em série dá isso. Bob repete, vê 1 e fica.")
            default: single
                ? lang.t("**Write skew**: nobody is on call. The picture was right and no row was written twice; only `SERIALIZABLE` notices.",
                         "**Write skew**: ninguém de plantão. A foto estava certa e nenhuma linha foi escrita duas vezes; só o `SERIALIZABLE` percebe.")
                : lang.t("**Write skew**: nobody is on call. Each decision was right on its own.", "**Write skew**: ninguém de plantão. Cada decisão, sozinha, estava certa.")
            }
        }
    }
}

/// A snapshot's stretch in the session's lane: it starts at the command that took it and grows
/// while it's valid.
private struct PhotoBand: View {
    @Environment(\.textScale) private var scale
    let session: String
    let range: ClosedRange<Int>?
    let index: Int
    let step: Int
    let acts: Bool

    var body: some View {
        let s = scale.figureScale, tint = LabTimeline.color(of: session)
        let covered = range.map { $0.contains(index) && index <= step } ?? false
        let first = range?.lowerBound == index, last = min(range?.upperBound ?? 0, step) == index
        ZStack {
            Rectangle().fill(Theme.hairline).frame(width: 1.5)
            if covered {
                UnevenRoundedRectangle(topLeadingRadius: first ? 9 : 0, bottomLeadingRadius: last ? 9 : 0, bottomTrailingRadius: last ? 9 : 0, topTrailingRadius: first ? 9 : 0, style: .continuous)
                    .fill(tint.opacity(0.32))
                    .frame(width: 22 * s)
                    .padding(.top, first ? 2 : 0)
                    .padding(.bottom, last ? 2 : 0)
            }
            if acts { SessionBadge(session: session, side: 17).background(Theme.panel, in: .circle) }
        }
        .frame(width: 28 * s)
        .accessibilityHidden(true)
    }
}
