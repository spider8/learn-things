import LearnCore
import LearnUI
import SwiftUI

enum SharedIndexFigures: String, FigureGroup {
    case shmHashProbe = "shm-hash-probe"
    case headerTwoCopies = "header-two-copies"
    case readMarks = "read-marks"
    case lockLadder = "lock-ladder"

    var body: some View {
        switch self {
        case .shmHashProbe: HashProbeFigure()
        case .headerTwoCopies: TwoCopiesFigure()
        case .readMarks: ReadMarksFigure()
        case .lockLadder: LockLadderFigure()
        }
    }
}

// MARK: The hash table lookup

/// The page list and the slots of block 0 of the `-shm`, for a log of four frames.
nonisolated struct HashProbe: Sendable {
    struct Visit: Sendable {
        let slot: Int
        /// The frame the slot holds; nil in an empty slot.
        let frame: Int?
        /// The best frame found so far.
        let best: Int?
    }

    static let pages = [7, 2, 7, 7814]
    static func slot(of page: Int) -> Int { (page * 383) & 8191 }

    /// The occupied slots, with each one's frame.
    static let slots: [Int: Int] = {
        var slots: [Int: Int] = [:]
        for (i, page) in pages.enumerated() {
            var slot = slot(of: page)
            while slots[slot] != nil { slot = (slot + 1) & 8191 }
            slots[slot] = i + 1
        }
        return slots
    }()

    /// The slots looked at to find the page in a snapshot with mark `mark`, up to the first empty one.
    static func visits(_ page: Int, mark: Int) -> [Visit] {
        var visits: [Visit] = [], slot = slot(of: page), best: Int?
        while let frame = slots[slot] {
            if frame <= mark, pages[frame - 1] == page { best = max(best ?? 0, frame) }
            visits.append(Visit(slot: slot, frame: frame, best: best))
            slot = (slot + 1) & 8191
        }
        return visits + [Visit(slot: slot, frame: nil, best: best)]
    }
}

private struct ProbeAnchors: PreferenceKey {
    enum Cell: Hashable { case slot(Int), frame(Int) }
    static let defaultValue: [Cell: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Cell: Anchor<CGRect>], nextValue: () -> [Cell: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}

private struct HashProbeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var page = 7
    @State private var mark = 4

    /// The slots in view, and where the table skips an empty stretch.
    private static let shown = [766, 767, 2681, 2682, 2683, 2684]

    var body: some View {
        let visits = HashProbe.visits(page, mark: mark)
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                HStack(spacing: 8) {
                    FigureNote(lang.t("page", "página"))
                    FigurePicker(label: lang.t("Page", "Página"), selection: $page, options: [7, 2, 7814].map { ($0, lang.number($0)) })
                }
                HStack(spacing: 8) {
                    FigureNote(lang.t("mark", "marca"))
                    FigurePicker(label: lang.t("Mark", "Marca"), selection: $mark, options: [2, 4].map { ($0, "\($0)") })
                }
            }
            FigureSteps(notes: [start] + visits.map(note), pace: .milliseconds(2000)) { step in
                let visit = step > 0 ? visits[step - 1] : nil
                HStack(alignment: .top, spacing: 46 * scale.figureScale) {
                    VStack(spacing: 5) {
                        FigureTitle(lang.t("hash table", "tabela de hash"), color: TokenPalette.type).multilineTextAlignment(.center)
                        ForEach(Self.shown, id: \.self) { slot in
                            if slot == 2681 { Image(systemName: "ellipsis").foregroundStyle(Theme.tertiary).frame(height: 14).accessibilityHidden(true) }
                            slotRow(slot, visit: visit, seen: visits.prefix(step).contains { $0.slot == slot })
                        }
                    }
                    VStack(spacing: 5) {
                        FigureTitle(lang.t("page of each frame", "página de cada quadro"), color: TokenPalette.identifier).multilineTextAlignment(.center)
                        ForEach(1...4, id: \.self) { frame in frameRow(frame, visit: visit) }
                    }
                }
                .frame(maxWidth: 440 * scale.figureScale)
                .overlayPreferenceValue(ProbeAnchors.self) { anchors in
                    GeometryReader { box in
                        if let visit, let frame = visit.frame, let from = anchors[.slot(visit.slot)], let to = anchors[.frame(frame)] {
                            link(from: box[from], to: box[to]).id(step)
                        }
                    }
                }
            }
            .id("\(page) \(mark)")
        }
    }

    private func slotRow(_ slot: Int, visit: HashProbe.Visit?, seen: Bool) -> some View {
        let frame = HashProbe.slots[slot], lit = visit?.slot == slot
        return HStack(spacing: 7) {
            mono(lang.number(slot), color: Theme.secondary, bold: false).frame(maxWidth: .infinity, alignment: .trailing)
            cell(frame.map { lang.t("frame \($0)", "quadro \($0)") } ?? lang.t("empty", "vazia"), tint: TokenPalette.type, lit: lit, dim: frame == nil, seen: seen)
                .anchorPreference(key: ProbeAnchors.self, value: .bounds) { [.slot(slot): $0] }
        }
        .accessibilityElement(children: .combine)
    }

    private func frameRow(_ frame: Int, visit: HashProbe.Visit?) -> some View {
        let beyond = frame > mark
        let pages = HashProbe.pages[frame - 1]
        let lit = visit?.frame == frame, best = visit?.best == frame
        let tint = best ? Theme.pass : lit && pages != page ? Theme.fail : beyond && lit ? Theme.warn : TokenPalette.identifier
        return HStack(spacing: 7) {
            mono("\(frame)", color: Theme.secondary, bold: false)
            cell(lang.t("page \(lang.number(pages))", "página \(lang.number(pages))"), tint: tint, lit: lit || best, dim: beyond, seen: false)
                .anchorPreference(key: ProbeAnchors.self, value: .bounds) { [.frame(frame): $0] }
            Image(systemName: "checkmark.circle.fill")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.pass)
                .opacity(best ? 1 : 0)
                .accessibilityHidden(!best)
                .accessibilityLabel(lang.t("best so far", "o melhor até aqui"))
        }
        .accessibilityElement(children: .combine)
    }

    private func cell(_ text: String, tint: Color, lit: Bool, dim: Bool, seen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return mono(text, color: lit ? tint : dim ? Theme.tertiary : Theme.text, bold: lit)
            .frame(width: 104 * scale.figureScale, height: 25 * scale.figureScale)
            .background(tint.opacity(lit ? 0.26 : seen ? 0.12 : dim ? 0 : 0.08), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.95 : 0.4), style: StrokeStyle(lineWidth: lit ? 1.5 : 1, dash: dim ? [4, 3] : [])))
    }

    private func mono(_ text: String, color: Color, bold: Bool) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: bold ? .bold : .regular, design: .monospaced))
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
    }

    private func link(from: CGRect, to: CGRect) -> some View {
        ProbeLink(from: CGPoint(x: from.maxX + 3, y: from.midY), to: CGPoint(x: to.minX - 20 * scale.figureScale, y: to.midY))
            .stroke(Theme.text.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }

    private var start: String {
        lang.t("Page \(lang.number(page)): `(\(page) × 383) & 8191` is **\(lang.number(HashProbe.slot(of: page)))**. The search starts at that slot.",
               "Página \(lang.number(page)): `(\(page) × 383) & 8191` dá **\(lang.number(HashProbe.slot(of: page)))**. A busca começa nessa vaga.")
    }

    private func note(_ visit: HashProbe.Visit) -> String {
        guard let frame = visit.frame else {
            let answer = visit.best.map { lang.t("The answer is **frame \($0)**.", "A resposta é o **quadro \($0)**.") }
                ?? lang.t("The page is **not in the log** for this reader, who goes to the database file.", "Para este leitor a página **não está no log**, e ele vai ao arquivo do banco.")
            return lang.t("Slot \(lang.number(visit.slot)) is empty, and the search ends. \(answer)", "A vaga \(lang.number(visit.slot)) está vazia, e a busca acaba. \(answer)")
        }
        let found = HashProbe.pages[frame - 1]
        if found != page {
            return lang.t("Frame \(frame) holds page \(lang.number(found)), which only shares the slots. The list settles it.", "O quadro \(frame) guarda a página \(lang.number(found)), que só divide as vagas. Quem decide é a lista.")
        }
        if frame > mark {
            return lang.t("Frame \(frame) holds page \(lang.number(page)), but it is past mark \(mark): it does not count.", "O quadro \(frame) guarda a página \(lang.number(page)), mas passa da marca \(mark): não conta.")
        }
        return lang.t("The slot points to frame \(frame), and the list says page \(lang.number(page)). It is the newest so far.", "A vaga aponta para o quadro \(frame), e a lista diz página \(lang.number(page)). É o mais novo até aqui.")
    }
}

/// A curve from the slot to the frame, with an arrowhead at the end.
private struct ProbeLink: Shape {
    let from: CGPoint
    let to: CGPoint

    func path(in rect: CGRect) -> Path {
        Path { path in
            let middle = (from.x + to.x) / 2
            path.move(to: from)
            path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
            path.move(to: CGPoint(x: to.x - 5, y: to.y - 4))
            path.addLine(to: to)
            path.addLine(to: CGPoint(x: to.x - 5, y: to.y + 4))
        }
    }
}

// MARK: The header in two copies

/// The writer writes the two copies in four halves, and the reader reads each copy at a moment,
/// from 0 (before everything) to 4 (after everything). One half is that of the frames, the other
/// that of the checksum.
nonisolated struct TwoCopies: Sendable {
    enum Verdict: Sendable { case accepted, different, badSum }
    struct Copy: Equatable, Sendable {
        /// `true` where the new version is already in place.
        let frames: Bool, sum: Bool
    }

    /// SQLite's order: all of copy 2, then copy 1. The reader reads 1 before 2.
    let secondFirst: Bool

    /// Copy `copy` (1 or 2) at moment `moment`.
    func copy(_ copy: Int, at moment: Int) -> Copy {
        let start = (copy == 2) == secondFirst ? 0 : 2
        return Copy(frames: moment > start, sum: moment > start + 1)
    }

    func verdict(_ first: Int, _ second: Int) -> Verdict {
        let (a, b) = (copy(1, at: first), copy(2, at: second))
        return a != b ? .different : a.frames == a.sum ? .accepted : .badSum
    }

    static let moments = (0...4).flatMap { first in (first...4).map { (first, $0) } }
}

private struct TwoCopiesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var chosen = (first: 1, second: 3)
    @State private var secondFirst = true

    private static let new = TokenPalette.identifier
    private static let reader = Theme.warn

    private var moments: (first: Int, second: Int) { photographed.map { [(0, 0), (1, 3), (3, 4), (2, 2), (4, 4)][$0 % 5] } ?? chosen }

    var body: some View {
        let race = TwoCopies(secondFirst: secondFirst)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("The writer starts with", "O escritor começa pela"), selection: $secondFirst, options: [
                (true, lang.t("writes copy 2 first", "grava a cópia 2 primeiro")),
                (false, lang.t("writes copy 1 first", "grava a cópia 1 primeiro")),
            ])
            VStack(alignment: .leading, spacing: 6) {
                FigureTitle(lang.t("The writer, from left to right", "O escritor, da esquerda para a direita"))
                writer
                slider(lang.t("the reader reads copy 1", "o leitor lê a cópia 1"), value: moments.first) { chosen = ($0, max($0, moments.second)) }
                slider(lang.t("and then copy 2", "e depois a cópia 2"), value: moments.second) { chosen = (min(moments.first, $0), $0) }
            }
            HStack(spacing: 10) {
                copy(1, race.copy(1, at: moments.first))
                Image(systemName: race.verdict(moments.first, moments.second) == .different ? "notequal" : "equal")
                    .font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(race.verdict(moments.first, moments.second) == .different ? Theme.warn : Theme.text)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityLabel(race.verdict(moments.first, moments.second) == .different ? lang.t("different", "diferentes") : lang.t("equal", "iguais"))
                copy(2, race.copy(2, at: moments.second))
            }
            verdict(race)
        }
        .frame(maxWidth: 500 * scale.figureScale)
        .animation(still ? nil : .smooth(duration: 0.3), value: chosen.first * 5 + chosen.second)
        .animation(still ? nil : .smooth(duration: 0.4), value: secondFirst)
    }

    /// The four halves in the order they are written, with the two moments of the reading on top.
    private var writer: some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { i in
                let copy = (i < 2) == secondFirst ? 2 : 1
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                VStack(spacing: 0) {
                    Text(lang.t("copy \(copy)", "cópia \(copy)")).fontWeight(.semibold).foregroundStyle(Self.new)
                    Text(i.isMultiple(of: 2) ? lang.t("frames", "quadros") : lang.t("checksum", "soma")).foregroundStyle(Theme.text)
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Self.new.opacity(copy == 1 ? 0.24 : 0.1), in: shape)
                .overlay(shape.strokeBorder(Self.new.opacity(0.5)))
            }
        }
        .overlay {
            GeometryReader { box in
                ForEach([1, 2], id: \.self) { copy in
                    let moment = copy == 1 ? moments.first : moments.second
                    Capsule().fill(Self.reader)
                        .frame(width: 3, height: box.size.height + 12)
                        .offset(x: (box.size.width + 4) * CGFloat(moment) / 4 - 3.5 + (moments.first == moments.second ? (copy == 1 ? -2.5 : 2.5) : 0), y: -4)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func slider(_ title: String, value: Int, set: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Slider(value: Binding(get: { Double(value) }, set: { set(Int($0.rounded())) }), in: 0...4, step: 1)
                .figureControls()
                .labelsHidden()
                .padding(.horizontal, -7)
                .accessibilityLabel(title)
                .accessibilityValue(lang.t("after \(value) of 4 writes", "depois de \(value) de 4 gravações"))
            FigureNote(title, color: Self.reader)
        }
        .padding(.top, 2)
    }

    private func copy(_ number: Int, _ copy: TwoCopies.Copy) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 5) {
            FigureNote(lang.t("copy \(number), as it was read", "cópia \(number), como foi lida"), lines: .center)
            HStack(spacing: 4) {
                half(copy.frames ? lang.t("9 frames", "9 quadros") : lang.t("4 frames", "4 quadros"), new: copy.frames)
                half(copy.sum ? lang.t("sum of 9", "soma do 9") : lang.t("sum of 4", "soma do 4"), new: copy.sum)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func half(_ text: String, new: Bool) -> some View {
        let tint = new ? Self.new : Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(new ? Self.new : Theme.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(tint.opacity(new ? 0.22 : 0.06), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: new ? [] : [4, 3])))
    }

    private func verdict(_ race: TwoCopies) -> some View {
        let texts: [(FigureVerdict.Kind, String)] = [
            (.good, lang.t("Accepted: the copies are equal and the checksum matches. The header is a whole one, 4 frames or 9.",
                           "Aceito: as cópias são iguais e a soma bate. O cabeçalho é um inteiro, o de 4 quadros ou o de 9.")),
            (.wait, lang.t("Refused: the copies are different, so the writer was in the middle. The reader reads again.",
                           "Recusado: as cópias são diferentes, então o escritor estava no meio. O leitor lê de novo.")),
            (.bad, lang.t("Equal and wrong: both copies were caught half written. Only the checksum sees it.",
                          "Iguais e erradas: as duas foram pegas pela metade. Só a soma percebe.")),
        ]
        let (kind, text) = texts[[.accepted, .different, .badSum].firstIndex(of: race.verdict(moments.first, moments.second))!]
        return VStack(spacing: 8) {
            FigureVerdict(kind: kind, text: text, reserving: texts.map(\.1))
            FigureNote(secondFirst
                ? lang.t("In this order, no pair of moments gives two equal copies that are half written.", "Nesta ordem, nenhum par de momentos dá duas cópias iguais e pela metade.")
                : lang.t("In this order there is a pair that fools the comparison: copy 1 after the first write, copy 2 after the third.",
                         "Nesta ordem há um par que engana a comparação: a cópia 1 depois da primeira gravação, a 2 depois da terceira."),
                reserving: [lang.t("In this order there is a pair that fools the comparison: copy 1 after the first write, copy 2 after the third.",
                                   "Nesta ordem há um par que engana a comparação: a cópia 1 depois da primeira gravação, a 2 depois da terceira.")], lines: .center)
        }
    }
}

// MARK: The read marks

/// Readers that arrive and leave, and the checkpoint, over the five marks of the `-shm`.
nonisolated struct ReadMarksRun: Sendable {
    enum Event: Equatable, Sendable {
        case start
        /// A reader arrives, with the log at `frames` frames.
        case open(String, frames: Int)
        case close(String)
        case checkpoint
    }

    struct Step: Sendable {
        let event: Event
        var frames: Int
        /// The value of each mark; nil for one that was never used.
        var marks: [Int?]
        /// Who holds each mark.
        var holders: [[String]]
        var copied: Int
        /// The mark the reader took, and whether it raised it.
        var taken: Int?
        var raised = false
    }

    static let events: [Event] = [
        .start, .open("C", frames: 7), .open("D", frames: 9), .checkpoint, .close("A"), .checkpoint,
        .open("E", frames: 10), .open("F", frames: 11), .open("G", frames: 12),
    ]

    static let steps: [Step] = {
        var now = Step(event: .start, frames: 7, marks: [0, 4, 7, nil, nil], holders: [[], ["A"], ["B"], [], []], copied: 0)
        return events.map { event in
            now = Step(event: event, frames: now.frames, marks: now.marks, holders: now.holders, copied: now.copied)
            switch event {
            case .start: break
            case .open(let who, let frames):
                now.frames = frames
                var best = (1...4).filter { now.marks[$0].map { $0 <= frames } ?? false }.max { now.marks[$0]! < now.marks[$1]! }
                if best.map({ now.marks[$0]! < frames }) ?? true, let free = (1...4).first(where: { now.holders[$0].isEmpty }) {
                    now.marks[free] = frames
                    now.raised = true
                    best = free
                }
                now.taken = best
                now.holders[best!].append(who)
            case .close(let who): now.holders = now.holders.map { $0.filter { $0 != who } }
            case .checkpoint: now.copied = (1...4).filter { !now.holders[$0].isEmpty }.compactMap { now.marks[$0] }.min() ?? now.frames
            }
            return now
        }
    }()
}

private struct ReadMarksFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let steps = ReadMarksRun.steps
    private static let frames = 12

    var body: some View {
        FigureSteps(notes: steps.map(note), pace: .milliseconds(2400)) { i in
            let step = steps[i]
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                GridRow {
                    label("log")
                    FrameColumns(count: Self.frames, gap: 3) {
                        ForEach(1...Self.frames, id: \.self) { frame in square(frame, step).columns(frame...frame) }
                    }
                }
                ForEach(0..<5, id: \.self) { mark in
                    GridRow {
                        label(lang.t("mark \(mark)", "marca \(mark)"))
                        row(mark, step)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.t("Mark \(mark): ", "Marca \(mark): ") + (step.marks[mark].map(String.init) ?? lang.t("never used", "nunca usada")))
                    .accessibilityValue(step.holders[mark].isEmpty ? lang.t("nobody holds it", "ninguém segura") : lang.t("held by ", "segura por ") + step.holders[mark].joined(separator: ", "))
                }
                GridRow {
                    label(lang.t("copied", "copiado"))
                    bar(step.copied, tint: Theme.pass, lit: step.event == .checkpoint) { Text(step.copied > 0 ? lang.t("up to \(step.copied)", "até \(step.copied)") : " ") }
                }
            }
            .frame(maxWidth: 520 * scale.figureScale)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize()
            .gridColumnAlignment(.trailing)
    }

    private func square(_ frame: Int, _ step: ReadMarksRun.Step) -> some View {
        let written = frame <= step.frames, copied = frame <= step.copied
        let tint = copied ? Theme.pass : Theme.secondary
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text("\(frame)")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.25, weight: .semibold).monospacedDigit())
            .foregroundStyle(written ? tint : Theme.tertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .frame(height: 26 * scale.figureScale)
            .background(tint.opacity(written ? 0.2 : 0), in: shape)
            .overlay(shape.strokeBorder((written ? tint : Theme.tertiary).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: written ? [] : [3, 3])))
            .accessibilityHidden(true)
    }

    private func row(_ mark: Int, _ step: ReadMarksRun.Step) -> some View {
        let holders = step.holders[mark], held = !holders.isEmpty
        return bar(step.marks[mark] ?? 0, tint: held ? Theme.warn : Theme.tertiary, lit: step.taken == mark) {
            HStack(spacing: 5) {
                Image(systemName: held ? "lock.fill" : "lock.open").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
                Text(held ? holders.joined(separator: " ") : mark == 0 ? lang.t("only the file", "só o arquivo") : step.marks[mark] == nil ? lang.t("never used", "nunca usada") : lang.t("free", "livre"))
            }
        }
    }

    /// A bar from frame 1 to the value. With value 0 only the text shows.
    private func bar(_ value: Int, tint: Color, lit: Bool, @ViewBuilder text: () -> some View) -> some View {
        let words = text()
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
        return GeometryReader { box in
            let width = value > 0 ? FrameColumns.frame(of: 1...value, count: Self.frames, gap: 3, width: box.size.width).width : 0
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    tint.opacity(lit ? 0.3 : 0.13)
                    Rectangle().fill(tint).frame(width: 3)
                }
                .clipShape(.rect(topLeadingRadius: Theme.chipRadius, bottomLeadingRadius: Theme.chipRadius))
                .frame(width: width)
                .opacity(value > 0 ? 1 : 0)
                words
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 26 * scale.figureScale)
    }

    private func note(_ step: ReadMarksRun.Step) -> String {
        switch step.event {
        case .start:
            return lang.t("The log has 7 frames. A reads with mark 1, at 4, and B with mark 2, at 7.", "O log tem 7 quadros. A lê com a marca 1, em 4, e B com a marca 2, em 7.")
        case .open(let who, let frames):
            let mark = step.taken!, value = step.marks[mark]!
            if value < frames {
                return lang.t("The log is at \(frames) and \(who) arrives. All four marks are held, so it settles for the largest, **\(value)**. It still reads all \(frames) frames: the mark only tells the checkpoint where to stop.",
                              "O log está em \(frames) e chega \(who). As quatro marcas estão presas, e ele se contenta com a maior, **\(value)**. Lê os \(frames) quadros do mesmo jeito: a marca só diz ao checkpoint onde parar.")
            }
            return step.raised
                ? lang.t("The log is at \(frames) and \(who) arrives. No mark says \(frames), so it raises mark \(mark), which nobody holds.",
                         "O log está em \(frames) e chega \(who). Nenhuma marca diz \(frames), e ele sobe a marca \(mark), que ninguém segura.")
                : lang.t("\(who) arrives and needs frame \(frames). Mark \(mark) already says that, and the two share it.",
                         "Chega \(who), que precisa do quadro \(frames). A marca \(mark) já diz isso, e os dois a dividem.")
        case .close(let who):
            return lang.t("\(who) finishes and lets go of its mark. The value stays there, and is worth nothing.", "\(who) termina e solta a marca. O valor continua lá, e não vale nada.")
        case .checkpoint:
            return lang.t("The checkpoint tries the lock of each mark. The smallest one held is at **\(step.copied)**, and the copy stops there.",
                          "O checkpoint tenta a trava de cada marca. A menor presa está em **\(step.copied)**, e a cópia para ali.")
        }
    }
}

// MARK: The locks without WAL

/// Three connections in journal mode. The test runs each command in SQLite and checks what it answers.
nonisolated struct LockLadder: Sendable {
    enum Level: Int, CaseIterable, Sendable {
        case unlocked, shared, reserved, pending, exclusive
        var name: String { "\(self)".uppercased() }
    }

    struct Step: Sendable {
        /// The connection, from 0 (A) to 2 (C); nil at the start.
        let who: Int?
        let sql: String
        var refused = false
        /// The level of each connection while the command runs.
        let levels: [Level]
    }

    static let steps = [
        Step(who: nil, sql: "", levels: [.unlocked, .unlocked, .unlocked]),
        Step(who: 0, sql: "BEGIN; SELECT", levels: [.shared, .unlocked, .unlocked]),
        Step(who: 1, sql: "BEGIN; UPDATE", levels: [.shared, .reserved, .unlocked]),
        Step(who: 2, sql: "SELECT", levels: [.shared, .reserved, .shared]),
        Step(who: 1, sql: "COMMIT", refused: true, levels: [.shared, .pending, .unlocked]),
        Step(who: 2, sql: "SELECT", refused: true, levels: [.shared, .pending, .unlocked]),
        Step(who: 0, sql: "COMMIT", levels: [.unlocked, .pending, .unlocked]),
        Step(who: 1, sql: "COMMIT", levels: [.unlocked, .exclusive, .unlocked]),
        Step(who: 2, sql: "SELECT", levels: [.unlocked, .unlocked, .shared]),
    ]
}

private struct LockLadderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let steps = LockLadder.steps
    private static let names = ["A", "B", "C"]
    private static let inks = [TokenPalette.keyword, TokenPalette.identifier, TokenPalette.type]

    var body: some View {
        FigureSteps(notes: steps.indices.map(note), pace: .milliseconds(2200)) { i in
            let step = steps[i]
            VStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { who in
                        VStack(spacing: 3) {
                            FigureTitle(Self.names[who], color: Self.inks[who])
                            FigureTag(text: step.who == who ? step.sql : " ", tint: step.refused ? Theme.fail : Self.inks[who], size: 11)
                                .opacity(step.who == who ? 1 : 0)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.leading, side + 8)
                VStack(spacing: 5) {
                    ForEach(LockLadder.Level.allCases.reversed(), id: \.self) { level in rung(level) }
                }
                .overlay { tokens(step) }
                FigureVerdict(kind: .bad, text: "`database is locked`")
                    .opacity(step.refused ? 1 : 0)
                    .accessibilityHidden(!step.refused)
            }
            .frame(maxWidth: 500 * scale.figureScale)
        }
    }

    private var side: CGFloat { 84 * scale.figureScale }
    private var height: CGFloat { 38 * scale.figureScale }

    /// A rung: the name of the lock and what it allows.
    private func rung(_ level: LockLadder.Level) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 8) {
            Text(level.name)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(level.rawValue >= LockLadder.Level.pending.rawValue ? Theme.warn : Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(width: side, alignment: .trailing)
            shape.fill(level == .unlocked ? .clear : level.rawValue >= LockLadder.Level.pending.rawValue ? Theme.warn.opacity(0.1) : Theme.fill)
                .overlay(shape.strokeBorder(Theme.hairline))
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    /// Each connection goes up and down in its own column.
    private func tokens(_ step: LockLadder.Step) -> some View {
        GeometryReader { box in
            let width = (box.size.width - side - 8) / 3
            ForEach(0..<3, id: \.self) { who in
                let level = step.levels[who]
                let refused = step.refused && step.who == who
                let row = LockLadder.Level.exclusive.rawValue - level.rawValue
                Text(Self.names[who])
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(refused ? Theme.fail : Self.inks[who])
                    .frame(width: 52 * scale.figureScale, height: height - 10)
                    .background((refused ? Theme.fail : Self.inks[who]).opacity(level == .unlocked ? 0.08 : 0.26), in: Capsule(style: .circular))
                    .overlay(Capsule(style: .circular).strokeBorder((refused ? Theme.fail : Self.inks[who]).opacity(step.who == who ? 1 : 0.5), lineWidth: step.who == who ? 2 : 1))
                    .position(x: side + 8 + width * (CGFloat(who) + 0.5), y: CGFloat(row) * (height + 5) + height / 2)
                    .accessibilityLabel("\(Self.names[who]): \(level.name)")
            }
        }
    }

    private func note(_ i: Int) -> String {
        switch i {
        case 0: lang.t("Three connections to a database in journal mode, and nobody holds a lock.", "Três conexões num banco em modo journal, e ninguém segura trava.")
        case 1: lang.t("A reads inside a transaction and keeps SHARED until it ends.", "A lê dentro de uma transação e fica com SHARED até terminar.")
        case 2: lang.t("B changes a row. RESERVED says it is going to write; the change is still in its memory.", "B muda uma linha. RESERVED avisa que vai escrever; a mudança ainda está na memória dele.")
        case 3: lang.t("C reads as usual: RESERVED does not get in the way of readers.", "C lê normalmente: RESERVED não atrapalha leitores.")
        case 4: lang.t("B wants to write over pages that A is reading. It is refused, and stays in PENDING.", "B quer gravar por cima de páginas que A está lendo. É recusado, e fica em PENDING.")
        case 5: lang.t("PENDING closes the door: C can no longer come in, and A does not get a successor.", "PENDING fecha a porta: C não entra mais, e A não ganha sucessor.")
        case 6: lang.t("A finishes. There are no readers left.", "A termina. Não sobra nenhum leitor.")
        case 7: lang.t("B repeats the `COMMIT`, gets EXCLUSIVE, writes, and lets everything go.", "B repete o `COMMIT`, consegue EXCLUSIVE, grava e solta tudo.")
        default: lang.t("C comes in and reads the new value.", "C entra e lê o valor novo.")
        }
    }
}
