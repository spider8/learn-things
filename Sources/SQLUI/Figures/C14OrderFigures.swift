import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 14: the column order of a composite index, seen as the range the query reads.
enum C14OrderFigures: String, FigureGroup {
    case compositeIndexOrder = "composite-index-order"

    var body: some View {
        switch self {
        case .compositeIndexOrder: CompositeIndexFigure()
        }
    }
}

private struct CompositeIndexFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = CompositeIndex.Query.both

    private static let all = CompositeIndex.Query.allCases.map { CompositeIndex($0) }

    var body: some View {
        let index = photographed.map { $0 % Self.all.count } ?? CompositeIndex.Query.allCases.firstIndex(of: chosen)!, shown = Self.all[index]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Condition", "Condição"), selection: $chosen, options: CompositeIndex.Query.allCases.map { ($0, name($0)) })
            LiveSQL(command(shown.query), reserving: CompositeIndex.Query.allCases.map(command))
            ForEach(shown.readings.indices, id: \.self) { ReadingCard(reading: shown.readings[$0], query: shown.query) }
            FigureNote(note(shown.query), reserving: CompositeIndex.Query.allCases.map(note), lines: .center)
                .frame(maxWidth: 600 * scale.figureScale)
        }
        .animation(.snappy, value: chosen)
    }

    private func command(_ query: CompositeIndex.Query) -> String { "WHERE " + query.condition.replacing(" AND ", with: "\n  AND ") }

    private func name(_ query: CompositeIndex.Query) -> String {
        switch query {
        case .both: lang.t("type and two weeks", "tipo e quinzena")
        case .interval: lang.t("two weeks", "só a quinzena")
        case .kind: lang.t("type", "só o tipo")
        case .user: lang.t("one user", "um usuário")
        case .error: lang.t("errors", "os erros")
        }
    }

    private func note(_ query: CompositeIndex.Query) -> String {
        switch query {
        case .both:
            lang.t("With the type first, the purchases of those two weeks are a single stretch: 450 entries read, and all of them match. With the date first, the two weeks are the stretch, and the purchases are ten pieces inside it: 10,080 entries for the same 450.",
                   "Com o tipo na frente, as compras da quinzena são um trecho só: 450 entradas lidas, e todas servem. Com a data na frente, o trecho é a quinzena, e as compras são dez pedaços dentro dele: 10.080 entradas para as mesmas 450.")
        case .interval:
            lang.t("Now the index that starts with the date is the one that reads a single stretch. The other one is still useful: there are only four types, and the scan skips from one to the next (a skip scan). It reads four stretches, with more descents and more pages.",
                   "Agora quem lê um trecho só é o índice que começa pela data. O outro ainda serve: são só quatro tipos, e a leitura salta de um para o seguinte (skip scan). Ele lê quatro trechos, com mais descidas e mais páginas.")
        case .kind:
            lang.t("With the type first, the 9,000 purchases sit together. With the date first, they are in 200 pieces from one end to the other, and the whole index would have to be read. The planner prefers the `Seq Scan`.",
                   "Com o tipo na frente, as 9.000 compras estão juntas. Com a data na frente, elas estão em 200 pedaços, de ponta a ponta, e o índice teria de ser lido inteiro. O planner prefere o `Seq Scan`.")
        case .user:
            lang.t("The index that starts with the type has the users in order only within each type. With four types, the skip scan makes two descents in each one, to find the type and then the user: eight in all, against a single one.",
                   "O índice que começa pelo tipo só tem os usuários em ordem dentro de cada tipo. Com quatro tipos, o skip scan desce duas vezes em cada um, para achar o tipo e depois o usuário: oito no total, contra uma só.")
        case .error:
            lang.t("Here there is nothing to gain by skipping: with the user first, there would be 20,000 users to jump over. The index is read from end to end, and 199,000 of the 200,000 entries are thrown away.",
                   "Aqui saltar não compensa: com o usuário na frente, seriam 20.000 usuários para pular. O índice é lido de ponta a ponta, e 199.000 das 200.000 entradas são jogadas fora.")
        }
    }
}

/// An index: the columns, the strip of entries with the range read, that range up close and what it cost.
private struct ReadingCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let reading: CompositeIndex.Reading
    let query: CompositeIndex.Query

    private static let count = EventsTable.rows

    private var font: Font { Theme.scaled(11, scale: scale, maxFactor: 1.4) }
    private var byKind: Bool { reading.columns[0] == "type" }
    /// The continuous range that is too short to be seen on the whole strip.
    private var close: Range<Int>? { reading.read.count == 1 && reading.entries < Self.count / 5 ? reading.read[0] : nil }

    var body: some View {
        FigureTile(tint: reading.kept == reading.entries ? AccessInk.kept : nil) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 5) {
                    Text(lang.t("index on", "índice em")).font(font).foregroundStyle(Theme.secondary)
                    ForEach(reading.columns, id: \.self) { KeyChip($0, look: $0 == reading.columns[0] ? .lit : .plain) }
                }
                VStack(spacing: 0) {
                    strip
                    lens
                    if let close {
                        Ribbon(count: close.count, tint: AccessInk.wasted, marks: reading.hits.map { .init(range: $0.lowerBound - close.lowerBound..<$0.upperBound - close.lowerBound, tint: AccessInk.kept) }, height: 16)
                    } else {
                        Text(reading.read.count > 1 ? lang.t("\(reading.read.count) stretches, one per type", "\(reading.read.count) trechos, um por tipo") : lang.t("the whole index", "o índice inteiro"))
                            .font(font).foregroundStyle(Theme.secondary).frame(height: 16 * scale.figureScale)
                    }
                }
                ScoreRow {
                    ScoreTile(lang.number(reading.entries), lang.t("entries read", "entradas lidas"), tint: reading.entries == reading.kept ? AccessInk.kept : AccessInk.wasted, minimum: 74)
                    ScoreTile(lang.number(reading.kept), lang.t("that match", "que servem"), tint: AccessInk.kept, minimum: 74)
                    ScoreTile(lang.number(reading.searches), reading.searches == 1 ? lang.t("descent", "descida") : lang.t("descents", "descidas"), tint: AccessInk.now, lit: reading.searches > 1, minimum: 66)
                    ScoreTile(lang.number(reading.pages), lang.t("index pages", "páginas do índice"), tint: AccessInk.index, minimum: 74)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// The 200 thousand entries, with the first column's groups and where each descent landed.
    private var strip: some View {
        VStack(spacing: 2) {
            labels(above: true)
            Canvas { context, size in
                for landing in reading.landings {
                    let x = min(max(size.width * CGFloat(landing) / CGFloat(Self.count), 4), size.width - 4)
                    context.fill(Path { $0.move(to: CGPoint(x: x - 4, y: 0)); $0.addLine(to: CGPoint(x: x + 4, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)); $0.closeSubpath() }, with: .color(AccessInk.now))
                }
            }
            .frame(height: 7 * scale.figureScale)
            Ribbon(count: Self.count, tint: AccessInk.index,
                   marks: (reading.kept == reading.entries ? [] : reading.read.map { .init(range: $0, tint: AccessInk.wasted.opacity(0.55)) }) + (close == nil || reading.kept == reading.entries ? reading.hits : []).map { .init(range: $0, tint: AccessInk.kept) },
                   height: 20, least: reading.hits.count > 20 ? 1 : 3)
                .overlay { separators }
            labels(above: false)
        }
    }

    private var separators: some View {
        GeometryReader { proxy in
            ForEach(reading.groups.dropFirst(), id: \.name) { group in
                Rectangle().fill(Theme.text.opacity(0.55)).frame(width: 1).offset(x: proxy.size.width * CGFloat(group.range.lowerBound) / CGFloat(Self.count))
            }
        }
    }

    /// `compra` and `erro` are narrow: one name goes above and the other below.
    private func labels(above: Bool) -> some View {
        ZStack(alignment: .leading) {
            Text(verbatim: " ").font(font)
            if byKind {
                GeometryReader { proxy in
                    ForEach(reading.groups.filter { ($0.name == "compra") == above }, id: \.name) { group in
                        let middle = CGFloat(group.range.lowerBound + group.range.upperBound) / 2 / CGFloat(Self.count)
                        Text(group.name).font(font).foregroundStyle(Theme.secondary).fixedSize().position(x: proxy.size.width * middle, y: proxy.size.height / 2)
                    }
                }
            } else if !above {
                HStack {
                    Text(query.partner == "created_at" ? lang.t("Jan 1", "1º jan") : lang.t("user 1", "usuário 1"))
                    Spacer()
                    Text(query.partner == "created_at" ? lang.t("Oct 5", "5 out") : lang.t("user 20,000", "usuário 20.000"))
                }
                .font(font).foregroundStyle(Theme.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The lines that open the range read out to the full width.
    private var lens: some View {
        Canvas { context, size in
            guard let close else { return }
            let unit = size.width / CGFloat(Self.count), from = CGFloat(close.lowerBound) * unit, to = max(CGFloat(close.upperBound) * unit, from + 3)
            let shape = Path { $0.move(to: CGPoint(x: from, y: 0)); $0.addLine(to: CGPoint(x: to, y: 0)); $0.addLine(to: CGPoint(x: size.width, y: size.height)); $0.addLine(to: CGPoint(x: 0, y: size.height)); $0.closeSubpath() }
            context.fill(shape, with: .color((reading.kept == reading.entries ? AccessInk.kept : AccessInk.wasted).opacity(0.12)))
        }
        .frame(height: 14 * scale.figureScale)
        .accessibilityHidden(true)
    }
}
