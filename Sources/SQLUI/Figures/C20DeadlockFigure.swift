import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Two transfers that cross: the cycle closes like a ring, and the ruler shows why the victim is
/// whoever first completes a second of waiting after that.
struct DeadlockCycleFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var order = DeadlockStory.Order.crossed
    @State private var pause = 0.2

    var body: some View {
        let story = DeadlockStory(order, pause: pause, accounts: (lang.t("account 1", "conta 1"), lang.t("account 2", "conta 2")))
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { pickers }
                VStack(spacing: 8) { pickers }
            }
            FigureSteps(notes: story.script.steps.indices.map { note(story, $0) }, pace: .milliseconds(2200)) { step in
                VStack(spacing: 14) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 24) { drawings(story, step) }
                        VStack(spacing: 12) { drawings(story, step) }
                    }
                    LockTimeline(script: story.script, step: step, clock: story.seconds.map { time($0) + " s" }, remarks: remarks(story))
                }
            }
            .id("\(order.rawValue) \(pause)")
        }
    }

    @ViewBuilder private var pickers: some View {
        FigurePicker(label: lang.t("Order", "Ordem"), selection: $order, options: [
            (.crossed, lang.t("Each in its own order", "Cada uma na sua ordem")), (.byID, lang.t("Both by id", "As duas por id")),
        ])
        FigurePicker(label: lang.t("Pause", "Pausa"), selection: $pause, options: [
            (0.2, lang.t("0.2 s pause", "Pausa de 0,2 s")), (2, lang.t("2 s pause", "Pausa de 2 s")),
        ])
    }

    @ViewBuilder private func drawings(_ story: DeadlockStory, _ step: Int) -> some View {
        WaitRing(table: story.script.moments[step].table)
        WaitRuler(story: story, step: step)
    }

    private func time(_ seconds: Double) -> String { seconds.formatted(.number.precision(.fractionLength(1)).locale(lang.locale)) }

    private func remarks(_ story: DeadlockStory) -> [Int: String] {
        var remarks: [Int: String] = [:]
        for (index, step) in story.script.steps.enumerated() {
            if story.checksInVain(at: index) { remarks[index] = lang.t("1 s waiting: the detector runs and finds no cycle", "1 s de espera: o detector roda e não acha ciclo") }
            if case .fail = step.action { remarks[index] = lang.t("1 s waiting: the detector finds the cycle, `40P01`", "1 s de espera: o detector acha o ciclo, `40P01`") }
        }
        return remarks
    }

    private func note(_ story: DeadlockStory, _ step: Int) -> String {
        let item = story.script.steps[step], moment = story.script.moments[step], who = item.session
        if story.checksInVain(at: step) {
            return order == .crossed
                ? lang.t("A completes one second waiting and looks for a cycle. B is not waiting for anybody yet, so there is none. A will not look again.",
                         "A completa um segundo de espera e procura um ciclo. B ainda não espera por ninguém, então não há. A não procura de novo.")
                : lang.t("B looks for a cycle and finds none: A waits for nobody. It is just a wait, and it goes on.",
                         "B procura um ciclo e não acha: A não espera por ninguém. É só uma espera, e continua.")
        }
        switch item.action {
        case .fail:
            return who == "A"
                ? lang.t("A was the first to complete one second. It finds the cycle and aborts **itself**: B, who closed the cycle, goes on.",
                         "A foi quem primeiro completou um segundo. Acha o ciclo e aborta **a si mesma**: B, que fechou o ciclo, segue.")
                : lang.t("Now it is B who completes one second, and B who aborts. The same two transactions, another victim: only the clock changed.",
                         "Agora é B quem completa um segundo, e é B quem aborta. As mesmas duas transações, outra vítima: só o relógio mudou.")
        case .end where order == .crossed:
            return lang.t("The other one finishes. The victim has to run its transaction again from the start.", "A outra termina. A vítima precisa repetir a transação inteira.")
        case .end:
            return who == "A"
                ? lang.t("A lets go of both accounts, and B goes in. B waited, and nobody was aborted.", "A solta as duas contas, e B entra. B esperou, e ninguém foi abortado.")
                : lang.t("Both transfers are done. With a single order the ring never closes, whatever the pause.", "As duas transferências terminaram. Com uma ordem só, o anel nunca fecha, qualquer que seja a pausa.")
        default: break
        }
        switch (order, step) {
        case (_, 0): return lang.t("A transfers from account 1 to 2. It takes the row of account 1.", "A transfere da conta 1 para a 2. Pega a linha da conta 1.")
        case (.crossed, 1): return lang.t("B transfers from 2 to 1 and starts with the other row. So far nobody waits.", "B transfere da 2 para a 1 e começa pela outra linha. Até aqui ninguém espera.")
        case (.crossed, 2): return lang.t("A needs account 2, which is B's. It is a normal wait: B can still finish.", "A precisa da conta 2, que é de B. É uma espera normal: B ainda pode terminar.")
        case (.crossed, _): return lang.t("B needs account 1, which is A's, and the ring closes. Each waits for the other, and neither will finish alone.", "B precisa da conta 1, que é de A, e o anel se fecha. Cada uma espera a outra, e nenhuma vai terminar sozinha.")
        case (.byID, 1): return lang.t("B also starts with account 1, even though its money leaves account 2. It stops before having anything.", "B também começa pela conta 1, embora o dinheiro dela saia da 2. Para antes de ter qualquer coisa.")
        default:
            return moment.open.contains("A")
                ? lang.t("Account 2 is free, because B never got to it. A does not wait.", "A conta 2 está livre, porque B não chegou até ela. A não espera.")
                : lang.t("B goes on to account 2, with nobody in the way.", "B segue para a conta 2, sem ninguém no caminho.")
        }
    }
}

/// The ring: the two sessions on the sides, the accounts on top and below. A solid line links the
/// account to its owner, and a dashed one leaves whoever is waiting. When all four close, the ring
/// turns red.
private struct WaitRing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let table: LockTable

    private static let size = CGSize(width: 268, height: 150)

    var body: some View {
        let s = scale.figureScale
        let closed = table.deadlock(of: "A") != nil
        let accounts = [lang.t("account 2", "conta 2"), lang.t("account 1", "conta 1")]
        let left = CGPoint(x: 32 * s, y: 75 * s), right = CGPoint(x: 236 * s, y: 75 * s)
        ZStack {
            ForEach(0..<2, id: \.self) { i in
                let object = table.object(accounts[i]), y = (i == 0 ? 18 : 132) * s
                ForEach(["A", "B"], id: \.self) { session in
                    let owns = object.owners.contains { $0.session == session }, waits = object.queue.contains { $0.session == session }
                    let side = session == "A" ? left : right
                    let near = CGPoint(x: (session == "A" ? 90 : 178) * s, y: y)
                    let from = CGPoint(x: side.x, y: side.y + (i == 0 ? -20 : 20) * s)
                    RingEdge(from: owns ? near : from, to: owns ? from : near, bend: CGPoint(x: side.x, y: y))
                        .stroke(closed ? Theme.fail : owns ? LabTimeline.color(of: session) : Theme.warn, style: StrokeStyle(lineWidth: closed ? 2.6 : 2, lineCap: .round, lineJoin: .round, dash: waits ? [5, 4] : []))
                        .opacity(owns || waits ? 1 : 0)
                }
                account(accounts[i], owner: object.owners.first?.session).position(x: 134 * s, y: y)
            }
            SessionBadge(session: "A", side: 34).position(left)
            SessionBadge(session: "B", side: 34).position(right)
            Text(closed ? lang.t("cycle", "ciclo") : waiting)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(closed ? Theme.fail : table.waiting.isEmpty ? Theme.secondary : Theme.warn)
                .multilineTextAlignment(.center)
                .frame(width: 130 * s)
                .position(x: 134 * s, y: 75 * s)
        }
        .frame(width: Self.size.width * s, height: Self.size.height * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(closed ? lang.t("Cycle: A waits for B, and B waits for A", "Ciclo: A espera B, e B espera A") : waiting)
    }

    private var waiting: String {
        guard let session = table.waiting.first else { return lang.t("nobody waits", "ninguém espera") }
        let other = table.blockers(of: session).first ?? ""
        return lang.t("\(session) waits for \(other)", "\(session) espera \(other)")
    }

    private func account(_ name: String, owner: String?) -> some View {
        let tint = owner.map { LabTimeline.color(of: $0) } ?? Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 5) {
            Image(systemName: owner == nil ? "lock.open" : "lock.fill").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(owner == nil ? Theme.secondary : tint)
            FigureTitle(name)
        }
        .fixedSize()
        .frame(width: 86 * scale.figureScale, height: 28 * scale.figureScale)
        .background(tint.opacity(owner == nil ? 0.08 : 0.2), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.7)))
    }
}

/// One side of the ring: straight, with a rounded corner and the arrowhead at the end.
private struct RingEdge: Shape {
    let from: CGPoint
    let to: CGPoint
    let bend: CGPoint

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: from)
            path.addArc(tangent1End: bend, tangent2End: to, radius: 14)
            path.addLine(to: to)
            let back = to.y == bend.y ? CGPoint(x: to.x > bend.x ? -6 : 6, y: 0) : CGPoint(x: 0, y: to.y > bend.y ? -6 : 6)
            let side = CGPoint(x: back.y * 0.75, y: back.x * 0.75)
            path.move(to: CGPoint(x: to.x + back.x + side.x, y: to.y + back.y + side.y))
            path.addLine(to: to)
            path.addLine(to: CGPoint(x: to.x + back.x - side.x, y: to.y + back.y - side.y))
        }
    }
}

/// The waits on a ruler of seconds, with a magnifier at the moment each session's detector runs.
private struct WaitRuler: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let story: DeadlockStory
    let step: Int

    private static let width: CGFloat = 268
    private static let end = 4.0

    private func x(_ seconds: Double) -> CGFloat { (26 + CGFloat(seconds / Self.end) * (Self.width - 36)) * scale.figureScale }

    var body: some View {
        let s = scale.figureScale, now = story.seconds[step]
        ZStack(alignment: .topLeading) {
            ForEach(0..<5, id: \.self) { second in
                Rectangle().fill(Theme.hairline).frame(width: 1, height: 74 * s).offset(x: x(Double(second)), y: 18 * s)
                Text("\(second) s").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
                    .fixedSize().frame(width: 40 * s).offset(x: x(Double(second)) - 20 * s)
            }
            ForEach(Array(["A", "B"].enumerated()), id: \.element) { row, session in
                let y = (26 + CGFloat(row) * 32) * s
                SessionBadge(session: session, side: 18).offset(y: y + 2 * s)
                if let wait = story.waits.first(where: { $0.session == session }), now >= wait.from {
                    let width = max(x(min(now, wait.to)) - x(wait.from), 3)
                    Stripes(tint: LabTimeline.color(of: session))
                        .frame(width: width, height: 22 * s)
                        .clipShape(.rect(cornerRadius: 3))
                        .offset(x: x(wait.from), y: y)
                    if let check = wait.check {
                        let ran = now >= check, found = session == story.victim
                        Image(systemName: "magnifyingglass")
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .bold))
                            .foregroundStyle(ran ? found ? Theme.fail : Theme.text : Theme.secondary)
                            .frame(width: 20 * s, height: 20 * s)
                            .background(Theme.panel, in: .circle)
                            .overlay(Circle().strokeBorder(ran ? found ? Theme.fail : Theme.secondary : Theme.tertiary, lineWidth: 1.4))
                            .offset(x: x(check) - 10 * s, y: y + 1 * s)
                    }
                }
            }
            Rectangle().fill(Theme.text).frame(width: 1.5, height: 74 * s).offset(x: x(now), y: 18 * s)
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                FigureNote(lang.t("the detector, 1 s into the wait", "o detector, com 1 s de espera"))
            }
            .offset(x: x(0), y: 100 * s)
        }
        .frame(width: Self.width * s, height: 122 * s, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Time of the waits", "Tempo das esperas"))
        .accessibilityValue(story.waits.filter { now >= $0.from }.map { wait in
            let time = (min(now, wait.to) - wait.from).formatted(.number.precision(.fractionLength(1)).locale(lang.locale))
            return lang.t("\(wait.session) has waited \(time) s", "\(wait.session) esperou \(time) s")
        }.joined(separator: ", "))
    }
}
