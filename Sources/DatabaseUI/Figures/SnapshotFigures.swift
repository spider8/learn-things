import LearnCore
import LearnUI
import SwiftUI

enum SnapshotFigures: String, FigureGroup {
    case snapshotTimeline = "snapshot-timeline"

    var body: some View {
        switch self {
        case .snapshotTimeline: SnapshotTimelineFigure()
        }
    }
}

/// Two readers and a checkpoint over the same log. A page version is the number of the frame that
/// brought it; 0 is the one already in the database file.
nonisolated struct SnapshotRun: Sendable {
    enum Event: Equatable, Sendable {
        case empty
        /// A transaction writes two frames and commits.
        case commit
        case open(Int)
        case read(Int, page: Int)
        case checkpoint
        case close(Int)
    }

    struct Step: Sendable {
        let event: Event
        var frames = 0
        /// The marks of A and B; nil for whoever isn't reading.
        var marks: [Int?] = [nil, nil]
        /// The database file: each page's version.
        var file = [2: 0, 5: 0, 7: 0]
        /// Where the page read came from: the frame, or nil for the database file. And the version that came.
        var source: Int?
        var version: Int?
        /// How far the checkpoint copied.
        var limit: Int?
    }

    static let log = CrashCheckpointsFigures.SampleLog.reads
    let steps: [Step]

    /// - waits: whether the checkpoint stops at the oldest mark, as it should, or copies the whole log.
    init(waits: Bool) {
        var events: [Event] = [.empty, .commit, .open(0), .commit, .open(1), .read(0, page: 2), .read(1, page: 2),
                               .read(0, page: 7), .read(1, page: 7), .checkpoint, .read(0, page: 7)]
        if waits { events += [.close(0), .checkpoint] }
        var now = Step(event: .empty)
        steps = events.map { event in
            now = Step(event: event, frames: now.frames, marks: now.marks, file: now.file)
            switch event {
            case .empty: break
            case .commit: now.frames += 2
            case .open(let reader): now.marks[reader] = now.frames
            case .close(let reader): now.marks[reader] = nil
            case .read(let reader, let page):
                now.source = Self.log.newest(page, upTo: now.marks[reader]!)
                now.version = now.source ?? now.file[page]!
            case .checkpoint:
                let limit = waits ? now.marks.compactMap(\.self).min() ?? now.frames : now.frames
                now.limit = limit
                for page in now.file.keys { now.file[page] = Self.log.newest(page, upTo: limit) ?? now.file[page] }
            }
            return now
        }
    }
}

private struct SnapshotTimelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var waits = true

    private static let pages = [2, 5, 7]
    private static let names = ["A", "B"]

    var body: some View {
        let steps = SnapshotRun(waits: waits).steps
        VStack(spacing: 14) {
            FigurePicker(label: "Checkpoint", selection: $waits, options: [
                (true, lang.t("copies up to the oldest mark", "copia até a marca mais antiga")),
                (false, lang.t("copies everything", "copia tudo")),
            ])
            FigureSteps(notes: steps.map(note), pace: .milliseconds(2200)) { i in
                let step = steps[i]
                VStack(spacing: 14) {
                    VStack(spacing: 6) {
                        FigureTitle("Log", color: TokenPalette.type)
                        FrameTape(cells: (1...4).map { frame($0, step) })
                        reach(step)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.many(step.frames, "frame in the log", "frames in the log", "quadro no log", "quadros no log"))
                    HStack(spacing: 10) {
                        ForEach(0..<2, id: \.self) { reader($0, steps, i) }
                    }
                    VStack(spacing: 6) {
                        FigureTitle(lang.t("Database file", "Arquivo do banco"), color: LogInk.database)
                        FrameTape(cells: Self.pages.enumerated().map { file($0, page: $1, step, previous: i > 0 ? steps[i - 1] : step) })
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.t("Database file: ", "Arquivo do banco: ") + Self.pages.map { lang.t("page \($0) ", "página \($0) ") + version(step.file[$0]!) }.joined(separator: ", "))
                }
                .frame(maxWidth: 480 * scale.figureScale)
            }
            .id(waits)
        }
    }

    // MARK: The log and what each one reaches in it

    private func frame(_ k: Int, _ step: SnapshotRun.Step) -> TapeCell {
        guard k <= step.frames else { return TapeCell(id: k, heading: lang.t("frame \(k)", "quadro \(k)"), small: " ", large: " ", outside: true) }
        var copied = false
        if step.event == .checkpoint { copied = step.file.values.contains(k) }
        return TapeCell(id: k, heading: lang.t("frame \(k)", "quadro \(k)"), small: lang.t("page", "página"), large: "\(SnapshotRun.log.pages[k - 1])",
                        tint: step.source == k || copied ? LogInk.newest : nil, commit: k.isMultiple(of: 2))
    }

    /// How far each reader's mark and the checkpoint's copy go, under the frames.
    private func reach(_ step: SnapshotRun.Step) -> some View {
        VStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { row in
                let limit = row == 2 ? step.limit : step.marks[row]
                let tint = row == 2 ? LogInk.newest : LogInk.mark
                GeometryReader { box in
                    let span = FrameColumns.frame(of: 1...max(limit ?? 1, 1), count: 4, gap: 4, width: box.size.width)
                    HStack(spacing: 0) {
                        Text(row == 2 ? "checkpoint" : lang.t("mark of \(Self.names[row]): \(limit ?? 0)", "marca de \(Self.names[row]): \(limit ?? 0)"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.25, weight: .semibold))
                            .foregroundStyle(tint)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                        Rectangle().fill(tint).frame(width: 3)
                    }
                    .frame(maxHeight: .infinity)
                    .background(tint.opacity(0.13))
                    .clipShape(.rect(topLeadingRadius: Theme.chipRadius, bottomLeadingRadius: Theme.chipRadius))
                    .frame(width: span.width)
                }
                .frame(height: 19 * scale.figureScale)
                .opacity(limit == nil ? 0 : 1)
            }
        }
    }

    // MARK: The readers

    /// What the reader read last, and whether it was from their snapshot.
    private func reader(_ who: Int, _ steps: [SnapshotRun.Step], _ i: Int) -> some View {
        let mark = steps[i].marks[who]
        let last = steps.prefix(i + 1).last { if case .read(who, _) = $0.event { true } else { false } }
        let closed = mark == nil && last != nil
        let future = last.map { ($0.version ?? 0) > ($0.marks[who] ?? 0) } ?? false
        let now = if case .read(who, _) = steps[i].event { true } else { false }
        let tint = future ? Theme.fail : now ? LogInk.newest : LogInk.mark
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 3) {
            FigureTitle(lang.t("Reader \(Self.names[who])", "Leitor \(Self.names[who])"), color: mark == nil ? Theme.secondary : tint)
            FigureNote(answer(last, closed: closed), color: future ? Theme.fail : Theme.text, reserving: [lang.t("page 7 from the database file", "página 7 do arquivo do banco")], lines: .center)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(now ? 0.18 : 0.06), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(mark == nil ? 0.2 : now ? 0.9 : 0.45), style: StrokeStyle(lineWidth: now ? 1.5 : 1, dash: mark == nil ? [4, 3] : [])))
        .opacity(mark == nil ? 0.65 : 1)
        .accessibilityElement(children: .combine)
    }

    private func answer(_ last: SnapshotRun.Step?, closed: Bool) -> String {
        if closed { return lang.t("finished", "terminou") }
        guard let last, case .read(_, let page) = last.event else { return " " }
        return last.source.map { lang.t("page \(page) from frame **\($0)**", "página \(page) do quadro **\($0)**") }
            ?? lang.t("page \(page) from the database file", "página \(page) do arquivo do banco")
    }

    // MARK: The database file

    private func file(_ i: Int, page: Int, _ step: SnapshotRun.Step, previous: SnapshotRun.Step) -> TapeCell {
        let current = step.file[page]!
        var read = false
        if case .read(_, page) = step.event { read = step.source == nil }
        let future = if case .read(let who, page) = step.event { step.source == nil && current > step.marks[who]! } else { false }
        return TapeCell(id: i + 1, heading: version(current), small: lang.t("page", "página"), large: "\(page)",
                        tint: future ? Theme.fail : read || current != previous.file[page] ? LogInk.newest : LogInk.database)
    }

    private func version(_ frame: Int) -> String {
        frame == 0 ? lang.t("before the log", "de antes do log") : lang.t("from frame \(frame)", "do quadro \(frame)")
    }

    // MARK: As notas

    private func note(_ step: SnapshotRun.Step) -> String {
        switch step.event {
        case .empty:
            lang.t("The log is empty, and the three pages are in the database file.", "O log está vazio, e as três páginas estão no arquivo do banco.")
        case .commit:
            step.frames == 2
                ? lang.t("A transaction changes pages 2 and 5. The seal on frame 2 is the commit.", "Uma transação muda as páginas 2 e 5. O selo no quadro 2 é o commit.")
                : lang.t("Another transaction changes pages 2 and 7. A's mark does not move.", "Outra transação muda as páginas 2 e 7. A marca de A não anda.")
        case .open(let who):
            lang.t("\(Self.names[who]) opens a transaction and writes down where the log ends: its mark is **\(step.marks[who]!)**.",
                   "\(Self.names[who]) abre uma transação e anota onde o log acaba: a marca é **\(step.marks[who]!)**.")
        case .read(let who, let page):
            read(who, page, step)
        case .checkpoint:
            checkpoint(step)
        case .close(let who):
            lang.t("\(Self.names[who]) finishes. The oldest mark is now B's.", "\(Self.names[who]) termina. A marca mais antiga agora é a de B.")
        }
    }

    private func read(_ who: Int, _ page: Int, _ step: SnapshotRun.Step) -> String {
        let name = Self.names[who], mark = step.marks[who]!
        if let source = step.source {
            return page == 2 && who == 0
                ? lang.t("A looks for page 2 up to frame \(mark) and finds frame \(source). Frame 3 is newer, and is past its mark.", "A procura a página 2 até o quadro \(mark) e acha o quadro \(source). O quadro 3 é mais novo e passa da marca.")
                : lang.t("\(name) looks for page \(page) up to frame \(mark) and finds frame \(source).", "\(name) procura a página \(page) até o quadro \(mark) e acha o quadro \(source).")
        }
        if step.version! > mark {
            return lang.t("**A read the future.** Page 7 comes from the database file, and that file now has frame 4, committed after A started.",
                          "**A leu o futuro.** A página 7 vem do arquivo do banco, e ele agora tem o quadro 4, confirmado depois que A começou.")
        }
        return step.file[2] == 0
            ? lang.t("A finds no page 7 up to frame 2, and reads it from the database file.", "A não acha a página 7 até o quadro 2 e a lê do arquivo do banco.")
            : lang.t("A reads page 7 again and gets the same version. The checkpoint did not touch it.", "A lê a página 7 de novo e recebe a mesma versão. O checkpoint não mexeu nela.")
    }

    private func checkpoint(_ step: SnapshotRun.Step) -> String {
        if !waits {
            return lang.t("The checkpoint copies the whole log, as if nobody were reading.", "O checkpoint copia o log inteiro, como se ninguém estivesse lendo.")
        }
        return step.limit == 2
            ? lang.t("The checkpoint copies up to **2**, A's mark. Page 2 comes from frame 1, and page 7 waits.", "O checkpoint copia até **2**, a marca de A. A página 2 vem do quadro 1, e a 7 espera.")
            : lang.t("Now the checkpoint reaches frame 4. The log starts over when B also finishes.", "Agora o checkpoint chega ao quadro 4. O log recomeça quando B também terminar.")
    }
}
