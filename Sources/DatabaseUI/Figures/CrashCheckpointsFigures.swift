import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CrashCheckpointsFigures: String, FigureGroup {
    case walFormat = "wal-format"
    case recoveredLog = "recovered-log"
    case checkpointCopies = "checkpoint-copies"
    case oldestMark = "oldest-mark"

    var body: some View {
        switch self {
        case .walFormat: WalFormatFigure()
        case .recoveredLog: RecoveredLogFigure()
        case .checkpointCopies: CheckpointCopiesFigure()
        case .oldestMark: OldestMarkFigure()
        }
    }

    /// A sample log: the page of each frame and the frames with the commit.
    nonisolated struct SampleLog: Sendable {
        var pages: [Int] = []
        var commits: Set<Int> = []

        static let reads = SampleLog(pages: [2, 5, 2, 7])
        static let copies = SampleLog(pages: [2, 3, 2, 5])
        static let crashed = SampleLog(commits: [2, 4, 6])

        /// The newest frame of the page up to the limit; nil when it comes from the database file.
        func newest(_ page: Int, upTo limit: Int) -> Int? {
            (1...limit).last { pages[$0 - 1] == page }
        }

        /// How a frame ended up in the file after the crash.
        enum Health: CaseIterable, Sendable { case whole, torn, oldSalt }

        /// The last frame recovery accepts: that of the last commit before the first frame that isn't valid.
        func recovered(_ frames: [Health]) -> Int {
            let whole = frames.prefix { $0 == .whole }.count
            return commits.filter { $0 <= whole }.max() ?? 0
        }
    }

    nonisolated struct WalField: Sendable {
        let offset: Int
        let en: String
        let pt: String
        var value: String?
        var role = Role.plain

        enum Role { case plain, page, commit, salt, sum }
    }

    nonisolated static let headerFields = [
        WalField(offset: 0, en: "magic", pt: "magic", value: "0x377f0683"),
        WalField(offset: 4, en: "version", pt: "versão", value: "3007000"),
        WalField(offset: 8, en: "page size", pt: "tamanho da página", value: "4096"),
        WalField(offset: 12, en: "checkpoint number", pt: "número do checkpoint"),
        WalField(offset: 16, en: "salt 1", pt: "sal 1", role: .salt),
        WalField(offset: 20, en: "salt 2", pt: "sal 2", role: .salt),
        WalField(offset: 24, en: "checksum 1", pt: "soma 1", role: .sum),
        WalField(offset: 28, en: "checksum 2", pt: "soma 2", role: .sum),
    ]

    nonisolated static let frameFields = [
        WalField(offset: 0, en: "page number", pt: "número da página", role: .page),
        WalField(offset: 4, en: "commit: database size in pages, or\u{A0}0", pt: "commit: tamanho do banco em páginas, ou\u{A0}0", role: .commit),
        WalField(offset: 8, en: "salt 1", pt: "sal 1", role: .salt),
        WalField(offset: 12, en: "salt 2", pt: "sal 2", role: .salt),
        WalField(offset: 16, en: "checksum 1", pt: "soma 1", role: .sum),
        WalField(offset: 20, en: "checksum 2", pt: "soma 2", role: .sum),
    ]

    nonisolated static func frameOffset(_ k: Int) -> Int { 32 + (k - 1) * 4120 }
}

private typealias SampleLog = CrashCheckpointsFigures.SampleLog
private typealias WalField = CrashCheckpointsFigures.WalField

/// The colors of the log screen: green for what is valid, orange for a reader's mark and for what
/// isn't valid.
enum LogInk {
    static let newest = Theme.pass
    static let mark = Theme.warn
    static let invalid = Theme.warn
    static let commit = TokenPalette.type
    static let database = TokenPalette.identifier
}

/// Columns of equal width, one per frame; each child takes the range of columns it asked for.
struct FrameColumns: Layout {
    struct Span: LayoutValueKey { static let defaultValue = 1...1 }

    let count: Int
    var gap: CGFloat = 4

    static func frame(of span: ClosedRange<Int>, count: Int, gap: CGFloat, width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        let step = (width + gap) / CGFloat(count)
        return (CGFloat(span.lowerBound - 1) * step, CGFloat(span.count) * step - gap)
    }

    private func frame(_ view: LayoutSubview, in width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        Self.frame(of: view[Span.self], count: count, gap: gap, width: width)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 210, height: 0)).width
        return CGSize(width: width, height: subviews.map { $0.sizeThatFits(.init(width: frame($0, in: width).width, height: nil)).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let (x, width) = frame(view, in: bounds.width)
            view.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY), proposal: .init(width: width, height: bounds.height))
        }
    }
}

extension View {
    func columns(_ span: ClosedRange<Int>) -> some View { layoutValue(key: FrameColumns.Span.self, value: span) }
}

/// A frame of the log, or another slot of the same tape.
struct TapeCell: Identifiable {
    let id: Int
    var heading: String?
    var small: String?
    var large: String?
    var tint: Color?
    var commit = false
    /// Out of the reader's reach: dashed.
    var outside = false
    var torn = false
}

/// A span of the tape: how far a reader, a checkpoint or a transaction goes.
struct TapeSpan: Identifiable {
    let range: ClosedRange<Int>
    let label: String
    let tint: Color
    var id: String { label }
}

/// The frame tape, with one row of spans per item of `spans`.
struct FrameTape: View {
    @Environment(\.textScale) private var scale
    let cells: [TapeCell]
    var above: [[TapeSpan]] = []
    var below: [[TapeSpan]] = []

    var body: some View {
        VStack(spacing: 5) {
            rows(above)
            FrameColumns(count: cells.count) {
                ForEach(cells) { cell in
                    VStack(spacing: 3) {
                        if let heading = cell.heading {
                            text(heading, color: Theme.secondary, maxFactor: 1.25).lineLimit(1).minimumScaleFactor(0.91)
                        }
                        box(cell)
                    }
                    .columns(cell.id...cell.id)
                }
            }
            rows(below)
        }
    }

    private func rows(_ rows: [[TapeSpan]]) -> some View {
        ForEach(rows.indices, id: \.self) { i in
            FrameColumns(count: cells.count) {
                ForEach(rows[i]) { span in bar(span).columns(span.range) }
            }
        }
    }

    private func box(_ cell: TapeCell) -> some View {
        let tint = cell.tint ?? Theme.tertiary
        let shape = TornBox(torn: cell.torn)
        return VStack(spacing: 1) {
            if let small = cell.small { text(small, color: Theme.secondary) }
            if let large = cell.large {
                Text(large)
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                    .foregroundStyle(cell.outside ? Theme.secondary : Theme.text)
            }
            if cell.commit {
                Image(systemName: "checkmark.seal.fill").accessibilityRemoveTraits(.isSelected)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(LogInk.commit)
            }
        }
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 42 * scale.figureScale, maxHeight: .infinity)
        .visualEffect { [torn = cell.torn] content, box in
            // The number sits in the middle of the remaining piece, away from the cut.
            content.offset(x: torn ? -box.size.width * (1 - TornBox.kept) / 2 : 0)
        }
        .background(tint.opacity(cell.outside ? 0 : 0.18), in: shape)
        .overlay(shape.stroke(tint.opacity(0.65), style: StrokeStyle(lineWidth: 1, dash: cell.outside ? [4, 3] : [])))
    }

    /// The span ends in a thick stroke, under the last frame it reaches.
    private func bar(_ span: TapeSpan) -> some View {
        text(span.label, color: span.tint, maxFactor: 1.25)
            .fontWeight(.semibold)
            .padding(.vertical, 3)
            .padding(.trailing, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(span.tint.opacity(0.13))
            .overlay(alignment: .trailing) { Rectangle().fill(span.tint).frame(width: 3) }
            .clipShape(.rect(topLeadingRadius: Theme.chipRadius, bottomLeadingRadius: Theme.chipRadius))
    }

    private func text(_ text: String, color: Color, maxFactor: CGFloat = 1.4) -> some View {
        Text(text)
            .font(Theme.scaled(11, scale: scale, maxFactor: maxFactor))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A frame's box; the torn frame's ends halfway, in a zigzag cut.
struct TornBox: Shape {
    let torn: Bool
    /// How much of the width is left of the torn frame.
    static let kept: CGFloat = 0.78

    func path(in rect: CGRect) -> Path {
        guard torn else { return Path(roundedRect: rect, cornerRadius: Theme.chipRadius, style: .continuous) }
        let edge = rect.minX + rect.width * Self.kept
        let teeth = 6
        return Path { path in
            path.move(to: rect.origin)
            for i in 0...teeth {
                path.addLine(to: CGPoint(x: edge + (i.isMultiple(of: 2) ? 3 : -3), y: rect.minY + rect.height * CGFloat(i) / CGFloat(teeth)))
            }
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// The log and the marks of two readers; the checkpoint stops at the oldest.
private struct OldestMarkFigure: View {
    @Environment(\.appLanguage) private var lang
    private let readers = [("A", 2), ("B", 4)]

    var body: some View {
        let limit = readers.map(\.1).min() ?? 0
        VStack(spacing: 10) {
            FrameTape(
                cells: (1...4).map { TapeCell(id: $0, small: lang.t("frame", "quadro"), large: "\($0)") },
                below: readers.map { name, mark in
                    [TapeSpan(range: 1...mark, label: lang.t("reader \(name): mark \(mark)", "leitor \(name): marca \(mark)"), tint: LogInk.mark)]
                } + [[TapeSpan(range: 1...limit, label: "checkpoint", tint: LogInk.newest)]])
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("A log with frames 1 to 4. Reader A has mark 2, and reader B has mark 4.",
                                           "Um log com os quadros 1 a 4. O leitor A tem a marca 2, e o leitor B, a marca 4."))
            FigureNote(lang.t("The checkpoint may copy up to frame **\(limit)**, the oldest mark.",
                              "O checkpoint pode copiar até o quadro **\(limit)**, a marca mais antiga."))
        }
    }
}

/// What a checkpoint copies from a log of four frames, for each limit.
private struct CheckpointCopiesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var limit = 3
    private let log = SampleLog.copies

    var body: some View {
        let pages = Set(log.pages).sorted()
        let copied = pages.map { log.newest($0, upTo: limit) }
        VStack(spacing: 10) {
            FigurePicker(label: lang.t("Limit", "Limite"), selection: $limit,
                         options: log.pages.indices.map { ($0 + 1, lang.t("limit \($0 + 1)", "limite \($0 + 1)")) })
            FigureTitle("Log")
            FrameTape(cells: log.pages.enumerated().map { i, page in
                TapeCell(id: i + 1, heading: lang.t("frame \(i + 1)", "quadro \(i + 1)"), small: lang.t("page", "página"), large: "\(page)",
                         tint: copied.contains(i + 1) ? LogInk.newest : nil, outside: i + 1 > limit)
            }, above: [[TapeSpan(range: 1...limit, label: lang.t("limit \(limit)", "limite \(limit)"), tint: Theme.secondary)]])
            .accessibilityHidden(true)
            links(copied)
            FrameTape(cells: pages.indices.map { i in
                TapeCell(id: i + 1, heading: copied[i].map { lang.t("from frame \($0)", "do quadro \($0)") } ?? lang.t("waits", "espera"),
                         small: lang.t("page", "página"), large: "\(pages[i])",
                         tint: copied[i] == nil ? nil : LogInk.newest, outside: copied[i] == nil)
            })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(zip(pages, copied).map { page, frame in
                frame.map { lang.t("page \(page) from frame \($0)", "página \(page) do quadro \($0)") } ?? lang.t("page \(page) waits", "página \(page) espera")
            }.joined(separator: ", "))
            FigureTitle(lang.t("Database file, in page order", "Arquivo do banco, na ordem das páginas"))
            FigureNote(note(limit), reserving: (1...4).map(note), lines: .center)
        }
    }

    private func links(_ copied: [Int?]) -> some View {
        Canvas { context, size in
            for (i, frame) in copied.enumerated() {
                guard let frame else { continue }
                let from = center(frame, of: log.pages.count, in: size.width)
                let to = center(i + 1, of: copied.count, in: size.width)
                let tip = size.height - 1
                let line = Path { path in
                    path.move(to: CGPoint(x: from, y: 0))
                    path.addCurve(to: CGPoint(x: to, y: tip - 5), control1: CGPoint(x: from, y: tip * 0.5), control2: CGPoint(x: to, y: tip * 0.4))
                }
                let head = Path { path in
                    path.move(to: CGPoint(x: to - 4.5, y: tip - 7))
                    path.addLine(to: CGPoint(x: to + 4.5, y: tip - 7))
                    path.addLine(to: CGPoint(x: to, y: tip))
                    path.closeSubpath()
                }
                context.stroke(line, with: .color(LogInk.newest), lineWidth: 1.5)
                context.fill(head, with: .color(LogInk.newest))
            }
        }
        .frame(height: 34 * scale.figureScale)
        .padding(.vertical, -4)
        .accessibilityHidden(true)
    }

    private func center(_ column: Int, of count: Int, in width: CGFloat) -> CGFloat {
        let (x, column) = FrameColumns.frame(of: column...column, count: count, gap: 4, width: width)
        return x + column / 2
    }

    private func note(_ limit: Int) -> String {
        switch limit {
        case 1: lang.t("Pages 3 and 5 wait: frames 2 and 4 are past the limit.", "As páginas 3 e 5 esperam: os quadros 2 e 4 passam do limite.")
        case 2: lang.t("Page 2 comes from frame 1: frame 3 is newer, but it is past the limit.",
                       "A página 2 vem do quadro 1: o quadro 3 é mais novo, mas passa do limite.")
        case 3: lang.t("Page 2 comes from frame 3, newer than frame 1. Page 5 waits: frame 4 is past the limit.",
                       "A página 2 vem do quadro 3, mais novo que o quadro 1. A página 5 espera: o quadro 4 passa do limite.")
        default: lang.t("The whole log was copied. If nobody is reading it, it starts over.",
                        "O log inteiro foi copiado. Se ninguém o está lendo, ele recomeça.")
        }
    }
}

/// The log after a crash: a tap on a frame changes how it ended up, and the log ends somewhere else.
private struct RecoveredLogFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var frames: [SampleLog.Health] = [.whole, .whole, .whole, .whole, .whole, .torn]
    private let log = SampleLog.crashed

    var body: some View {
        let last = log.recovered(frames)
        let valid = frames.prefix { $0 == .whole }.count
        VStack(spacing: 10) {
            FigureNote(lang.t("Click a frame to change how the crash left it.", "Clique num quadro para mudar como a queda o deixou."), lines: .center)
            FrameTape(cells: frames.indices.map { i in
                TapeCell(id: i + 1, small: frames[i] == .oldSalt ? lang.t("salt", "sal") : nil, large: "\(i + 1)",
                         tint: i < last ? LogInk.newest : i < valid ? LogInk.invalid : frames[i] == .whole ? nil : Theme.fail,
                         commit: log.commits.contains(i + 1) && frames[i] == .whole, outside: i >= last, torn: frames[i] == .torn)
            }, below: [[TapeSpan(range: 1...max(last, 1), label: lang.t("the log ends here", "o log acaba aqui"), tint: last > 0 ? LogInk.newest : .clear)]])
            .overlay(alignment: .top) { buttons }
            VStack(alignment: .leading, spacing: 5) {
                line("checkmark.seal.fill", LogInk.newest, last == 0
                    ? lang.t("**No transaction** is whole: the database is the one in the file.", "**Nenhuma transação** está inteira: o banco é o do arquivo.")
                    : lang.t("**Frames 1 to \(last)** count: \(last) has the last commit.", "**Os quadros 1 a \(last)** valem: o \(last) tem o último commit."))
                line("hourglass", LogInk.invalid, waiting(last, valid))
                line(valid == frames.count ? "checkmark" : frames[valid] == .torn ? "scissors" : "clock.arrow.circlepath",
                     valid == frames.count ? LogInk.newest : Theme.fail, stop(valid))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: frames)
    }

    /// A transparent button over each frame, in the same column.
    private var buttons: some View {
        FrameColumns(count: frames.count) {
            ForEach(frames.indices, id: \.self) { i in
                Button {
                    let all = SampleLog.Health.allCases
                    frames[i] = all[(all.firstIndex(of: frames[i])! + 1) % all.count]
                } label: { Color.clear.frame(height: 46 * scale.figureScale).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("frame \(i + 1)", "quadro \(i + 1)"))
                    .accessibilityValue(name(frames[i]))
                    .columns(i + 1...i + 1)
            }
        }
    }

    private func name(_ health: SampleLog.Health) -> String {
        switch health {
        case .whole: lang.t("whole", "inteiro")
        case .torn: lang.t("torn", "rasgado")
        case .oldSalt: lang.t("old salt", "sal antigo")
        }
    }

    private func waiting(_ last: Int, _ valid: Int) -> String {
        valid > last
            ? lang.t("**Frame \(valid)** is whole, but has no commit after it.", "O **quadro \(valid)** está inteiro, mas sem commit depois.")
            : lang.t("No whole frame was left without its commit.", "Nenhum quadro inteiro ficou sem o seu commit.")
    }

    private func stop(_ valid: Int) -> String {
        guard valid < frames.count else { return lang.t("All six frames pass the checks.", "Os seis quadros passam nas conferências.") }
        let k = valid + 1
        return frames[valid] == .torn
            ? lang.t("**Frame \(k)** is torn: its checksum fails, and the reading stops.", "O **quadro \(k)** está rasgado: a soma falha, e a leitura para.")
            : lang.t("**Frame \(k)** has the salt of an older log, and the reading stops.", "O **quadro \(k)** tem o sal de um log anterior, e a leitura para.")
    }

    private func line(_ symbol: String, _ tint: Color, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 17 * scale.figureScale)
                .accessibilityHidden(true)
            FigureNote(text)
        }
    }
}

/// The -wal file, and the fields of the header and of each frame, eight bytes per row.
private struct WalFormatFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                FigureTitle(lang.t("The -wal file", "O arquivo -wal"))
                FrameTape(cells: [
                    TapeCell(id: 1, heading: "0", small: lang.t("header", "cabeçalho"), large: "32"),
                    frame(1),
                    frame(2),
                ])
                .accessibilityElement(children: .combine)
                FigureNote(lang.t("Above each part, the byte where it starts; inside, how many bytes it has. More frames follow.",
                                  "Em cima de cada parte, o byte onde ela começa; dentro, quantos bytes ela tem. Depois vêm mais quadros."))
            }
            fields(lang.t("Header: 32 bytes", "Cabeçalho: 32 bytes"), CrashCheckpointsFigures.headerFields)
            VStack(alignment: .leading, spacing: 4) {
                fields(lang.t("Each frame: 24 + 4096 bytes", "Cada quadro: 24 + 4096 bytes"), CrashCheckpointsFigures.frameFields)
                field(WalField(offset: 24, en: "the 4096 bytes of the page", pt: "os 4096 bytes da página", role: .page))
                    .frame(minHeight: 60 * scale.figureScale)
            }
        }
    }

    private func frame(_ k: Int) -> TapeCell {
        TapeCell(id: k + 1, heading: "\(CrashCheckpointsFigures.frameOffset(k))", small: lang.t("frame \(k)", "quadro \(k)"), large: "4120", tint: LogInk.database)
    }

    private func fields(_ title: String, _ fields: [WalField]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            FigureTitle(title).padding(.bottom, 2)
            ForEach(Array(stride(from: 0, to: fields.count, by: 2)), id: \.self) { i in
                FrameColumns(count: 2) {
                    field(fields[i]).columns(1...1)
                    field(fields[i + 1]).columns(2...2)
                }
            }
        }
    }

    private func field(_ field: WalField) -> some View {
        let tint = color(field.role)
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(field.offset)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(tint ?? Theme.secondary)
                .fixedSize()
                .frame(minWidth: 14 * scale.figureScale, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
                Text(lang.t(field.en, field.pt))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                if let value = field.value {
                    Text(value).font(Theme.scaled(11, scale: scale, maxFactor: 1.25, design: .monospaced)).foregroundStyle(Theme.secondary)
                }
            }
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background((tint ?? Theme.tertiary).opacity(0.14), in: shape)
        .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.5)))
        .accessibilityElement(children: .combine)
    }

    private func color(_ role: WalField.Role) -> Color? {
        switch role {
        case .plain: nil
        case .page: LogInk.database
        case .commit: LogInk.commit
        case .salt: TokenPalette.op
        case .sum: TokenPalette.keyword
        }
    }
}
