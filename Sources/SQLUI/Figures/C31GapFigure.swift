import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Room 1's schedule as a ruler: what a locking read holds in each database, and who wants to book
/// in the middle.
struct GapFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var engine = GapStory.Engine.innodb
    @State private var level = GapStory.Level.repeatableRead
    @State private var hour = 10

    var body: some View {
        let story = GapStory(engine, level, hour: hour)
        VStack(spacing: 14) {
            PickerRow {
                FigurePicker(label: lang.t("Database", "Banco"), selection: $engine, options: [(.postgres, "PostgreSQL"), (.innodb, "InnoDB")])
                FigurePicker(label: lang.t("Isolation level", "Nível de isolamento"), selection: $level, options: [(.readCommitted, "READ COMMITTED"), (.repeatableRead, "REPEATABLE READ")])
            }
            NamedPicker(label: lang.t("B wants", "B quer"), selection: $hour, options: GapStory.hours.map { ($0, lang.t("\($0):00", "\($0)h")) })
            FigureSteps(notes: notes(story), pace: .milliseconds(3000)) { step in
                VStack(spacing: 14) {
                    GapRuler(story: story, step: step)
                    LockTimeline(script: story.script, step: step, remarks: remarks(story))
                }
            }
            .id([engine.rawValue, level.rawValue, "\(hour)"])
        }
    }

    private func remarks(_ story: GapStory) -> [Int: String] {
        [0: lang.t("reads 3 rows and locks", "lê 3 linhas e trava"),
         2: lang.t("reads \(story.secondRead.count) rows", "lê \(story.secondRead.count) linhas")]
    }

    private func notes(_ story: GapStory) -> [String] {
        let gaps = GapStory.locksGaps(engine, level), taken = GapStory.booked.contains(hour), at = lang.t("\(hour):00", "\(hour)h")
        let first = gaps
            ? lang.t("InnoDB locks each row it read **and the empty space before it**: next-key locks. Nobody can be born between 9:00 and 14:00.",
                     "O InnoDB trava cada linha que leu **e o espaço vazio antes dela**: os next-key locks. Ninguém pode nascer entre as 9h e as 14h.")
            : engine == .innodb
                ? lang.t("In `READ COMMITTED`, InnoDB locks only the three rows. The spaces between them stay free.", "Em `READ COMMITTED`, o InnoDB trava só as três linhas. Os espaços entre elas ficam livres.")
                : lang.t("PostgreSQL locks the three rows that exist, at any level. There is no lock on what does not exist.", "O PostgreSQL trava as três linhas que existem, em qualquer nível. Não há trava sobre o que não existe.")
        let second = taken
            ? lang.t("Bruno's booking is a locked row. Changing it waits for A in both databases.", "A reserva de Bruno é uma linha travada. Mudá-la espera por A nos dois bancos.")
            : story.waits
                ? lang.t("\(at) is free, and B waits all the same: the space is locked. B has nothing to do with the bookings A read.",
                         "O horário das \(at) está livre, e B espera mesmo assim: o espaço está travado. B não tem nada a ver com as reservas que A leu.")
                : lang.t("\(at) is free and nothing locks the space. B goes in and commits, in the middle of what A read.",
                         "O horário das \(at) está livre e nada trava o espaço. B entra e grava, no meio do que A leu.")
        let third = taken || story.waits
            ? lang.t("A repeats the read and gets the same three rows.", "A repete a leitura e recebe as mesmas três linhas.")
            : story.secondRead.count == 4
                ? lang.t("A repeats the same read and gets **four** rows: a phantom. The three locks did not prevent it.", "A repete a mesma leitura e recebe **quatro** linhas: um fantasma. As três travas não o impediram.")
                : lang.t("A repeats the read and gets three rows, because it still looks at the snapshot of its first command. The \(at) booking exists, and A does not know.",
                         "A repete a leitura e recebe três linhas, porque continua no snapshot do primeiro comando. A reserva das \(at) existe, e A não sabe.")
        let last = story.waits
            ? taken ? lang.t("A ends, and B changes the row.", "A termina, e B muda a linha.")
                    : lang.t("A ends, and only now B gets \(at). No phantom, and the price was a neighbor standing still.", "A termina, e só agora B consegue as \(at). Não houve fantasma, e o preço foi um vizinho parado.")
            : lang.t("A ends. Nobody waited. If the rule was “no new booking while I look”, this lock did not enforce it.",
                     "A termina. Ninguém esperou. Se a regra era “nenhuma reserva nova enquanto eu olho”, esta trava não a garantiu.")
        return [first, second, third, last]
    }
}

private struct GapRuler: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 520
    let story: GapStory
    let step: Int

    private static let hours = 8...15
    private var k: CGFloat { scale.figureScale }
    private func x(_ hour: Double) -> CGFloat { width * (hour - Double(Self.hours.lowerBound) + 0.5) / Double(Self.hours.count) }

    var body: some View {
        let locked = step < 3, gaps = locked && GapStory.locksGaps(story.engine, story.level)
        let waits = story.script.moments[step].waiting["B"] != nil
        let a = LabTimeline.color(of: "A"), b = LabTimeline.color(of: "B")
        let row = 30 * k, line = 74 * k, cell = min(54 * k, width / 8 - 3)
        ZStack(alignment: .topLeading) {
            ForEach(GapStory.gaps, id: \.self) { gap in
                let from = x(Double(gap.lowerBound)) + cell / 2 + 2, to = x(Double(gap.upperBound)) - cell / 2 - 2
                Stripes(tint: a)
                    .overlay(Rectangle().strokeBorder(a.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                    .framed(CGRect(x: from, y: line - row / 2 + 4, width: max(0, to - from), height: row - 8))
                    .opacity(gaps ? 1 : 0)
            }
            Rectangle().fill(Theme.hairline).framed(CGRect(x: 0, y: line + row / 2 + 3 * k, width: width, height: 1.5))
            ForEach(Self.hours, id: \.self) { hour in
                Text(verbatim: lang.t("\(hour):00", "\(hour)h"))
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, design: .monospaced)).foregroundStyle(Theme.secondary).fixedSize()
                    .position(x: x(Double(hour)), y: line + row / 2 + 14 * k)
            }
            ForEach(GapStory.booked, id: \.self) { hour in
                SceneCell(text: name(hour), tint: locked ? a : Theme.tertiary, look: locked ? .lit : .plain)
                    .overlay(alignment: .topTrailing) {
                        if locked { Image(systemName: "lock.fill").font(.system(size: 9 * k)).foregroundStyle(a).offset(x: 3 * k, y: -7 * k) }
                    }
                    .framed(CGRect(x: x(Double(hour)) - cell / 2, y: line - row / 2, width: cell, height: row))
            }
            if step >= 1, !GapStory.booked.contains(story.hour) {
                SceneCell(text: "Davi", tint: b, look: waits ? .ghost : .lit)
                    .overlay(alignment: .topTrailing) {
                        if waits { Image(systemName: "hourglass").font(.system(size: 10 * k)).foregroundStyle(Theme.warn).offset(x: 4 * k, y: -8 * k) }
                    }
                    .framed(CGRect(x: x(Double(story.hour)) - cell / 2, y: waits ? 12 * k : line - row / 2, width: cell, height: row))
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: 600 * k)
        .frame(height: line + row / 2 + 22 * k)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Room 1", "Sala 1"))
        .accessibilityValue(story.rows(at: step).map { lang.t("\($0):00", "\($0)h") }.joined(separator: ", ") + (gaps ? lang.t("; the spaces between them are locked", "; os espaços entre elas estão travados") : ""))
    }

    private func name(_ hour: Int) -> String {
        [9: "Ana", 11: step == 3 && story.hour == 11 ? "Davi" : "Bruno", 14: "Carla"][hour] ?? ""
    }
}
