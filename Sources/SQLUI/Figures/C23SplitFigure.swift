import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A full leaf that splits, with the blocks of the chapter's `sp` table, and what the arrival order
/// does to the whole index.
struct SplitFigure: View {
    private enum Part { case split, order }
    @Environment(\.appLanguage) private var lang
    @State private var part = Part.split

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("What to watch", "O que ver"), selection: $part, options: [
                (.split, lang.t("One split up close", "Um split de perto")),
                (.order, lang.t("The order of arrival", "A ordem de chegada")),
            ])
            switch part {
            case .split: SplitWalk()
            case .order: ArrivalOrder()
            }
        }
    }
}

private struct SplitWalk: View {
    @Environment(\.appLanguage) private var lang
    private static let story = SplitStory()

    var body: some View {
        let story = Self.story, cut = story.separator
        FigureSteps(notes: [
            lang.t("Block 3 is the parent, with one entry per leaf. Leaf 1 holds the even keys from 2 to 732, and its **high key** says where it ends: 734 already lives next door.",
                   "O bloco 3 é o pai, com uma entrada por folha. A folha 1 guarda as chaves pares de 2 a 732, e a **high key** diz onde ela acaba: a 734 já mora na vizinha."),
            lang.t("The odd keys 3 to 81 arrive, all of them for leaf 1. With 406 keys and the high key, its 407 places are taken. Nothing else in the tree changed.",
                   "Chegam as chaves ímpares de 3 a 81, todas para a folha 1. Com 406 chaves e a high key, os 407 lugares acabaram. Nada mais mudou na árvore."),
            lang.t("Key **\(story.extra)** doesn't fit. PostgreSQL looks for the cut that leaves both sides with the same free space, and finds it just before \(cut).",
                   "A chave **\(story.extra)** não cabe. O PostgreSQL procura o corte que deixa os dois lados com o mesmo espaço livre, e acha logo antes da \(cut)."),
            lang.t("Block 8 is born to the right, and the upper half moves there. Leaf 1 gets \(cut) as its high key, and the neighbor links become 1 → 8 → 2. The parent doesn't know yet, and the tree is already right.",
                   "Nasce o bloco 8, à direita, e a metade de cima muda para lá. A folha 1 ganha a \(cut) como high key, e os vizinhos passam a ser 1 → 8 → 2. O pai ainda não sabe, e a árvore já está certa."),
            lang.t("A copy of the high key goes up: the parent gets `\(cut) → 8`. It had room, so the tree is no taller. If it were full, it would split the same way.",
                   "Uma cópia da high key sobe: o pai ganha `\(cut) → 8`. Ele tinha lugar, então a árvore não ficou mais alta. Se estivesse cheio, ele se dividiria do mesmo jeito."),
        ], pace: .milliseconds(3200)) { step in
            SplitStage(story: story, step: step)
        }
    }
}

/// The parent and the leaves, in each step's position. The half that changes page is the same bar moving.
private struct SplitStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let story: SplitStory
    let step: Int

    private var k: CGFloat { scale.figureScale }
    private var index: IntIndex { step == 0 ? story.before : step < 3 ? story.full : story.after }
    private var height: CGFloat { 188 * k }

    var body: some View {
        GeometryReader { proxy in
            let place = Places(width: min(proxy.size.width, 640 * k), k: k, index: index, taught: step != 3)
            ZStack(alignment: .topLeading) { drawing(place) }
                .frame(width: place.width, height: height, alignment: .topLeading)
                .frame(maxWidth: .infinity)
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    @ViewBuilder private func drawing(_ place: Places) -> some View {
        ForEach(place.entries) { entry in
            Tie(from: CGPoint(x: entry.rect.midX, y: entry.rect.maxY), to: place.top(of: entry.leaf))
                .stroke(entry.leaf == 8 ? Theme.warn : Theme.tertiary, style: StrokeStyle(lineWidth: entry.leaf == 8 ? 2 : 1.25, lineCap: .round))
                .transition(.opacity)
        }
        RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
            .fill(TokenPalette.keyword.opacity(0.08))
            .strokeBorder(TokenPalette.keyword.opacity(0.6))
            .framed(place.parent)
        text(lang.t("block 3 · parent", "bloco 3 · pai"), Theme.secondary, bold: true)
            .fixedSize()
            .position(x: place.parent.midX, y: 8 * k)
        ForEach(place.entries) { entry in
            // The new separator comes from leaf 1's high key, which keeps its own.
            chip(entry.text, entry.leaf == 8 ? Theme.warn : TokenPalette.keyword)
                .framed(entry.rect)
                .transition(entry.leaf == 8 ? .offset(y: 118 * k).combined(with: .opacity) : .opacity)
        }
        ForEach(place.links, id: \.0) { link in
            let new = step >= 3 && (link.0 == 1 || link.0 == 8)
            Arrow().stroke(new ? Theme.warn : Theme.tertiary, style: StrokeStyle(lineWidth: new ? 2 : 1.25, lineCap: .round, lineJoin: .round))
                .framed(link.1)
        }
        ForEach(place.wide, id: \.leaf.id) { leaf($0.leaf, $0.rect) }
        ForEach(place.thin, id: \.leaf.id) { stub($0.leaf, $0.rect) }
        ForEach(halves(place), id: \.id) { half in
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(half.tint.opacity(0.75))
                .framed(half.rect)
        }
        if step == 2, let one = place.wide.first {
            let x = halves(place)[2].rect.minX - 0.75
            Path { $0.move(to: CGPoint(x: x, y: one.rect.minY + 17 * k)); $0.addLine(to: CGPoint(x: x, y: one.rect.minY + 43 * k)) }
                .stroke(Theme.fail, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 3]))
                .transition(.opacity)
            chip("\(story.extra)", Theme.fail)
                .framed(CGRect(x: one.rect.minX - 2 * k, y: one.rect.minY - 25 * k, width: 28 * k, height: 20 * k))
                .transition(.offset(y: -14).combined(with: .opacity))
        }
    }

    private func leaf(_ leaf: IntIndex.Leaf, _ rect: CGRect) -> some View {
        let full = leaf.id == 1 && (step == 1 || step == 2), new = leaf.id == 8
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 2 * k) {
            text(lang.t("block \(leaf.id)", "bloco \(leaf.id)"), Theme.text, bold: true)
            RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(Theme.fill).frame(height: 16 * k)
            text(lang.t("\(leaf.keys.first!) to \(leaf.keys.last!)", "\(leaf.keys.first!) a \(leaf.keys.last!)"), Theme.text)
            text(lang.t("\(leaf.keys.count) keys", "\(leaf.keys.count) chaves"), full ? Theme.warn : Theme.secondary, bold: full)
            text("high key \(leaf.high!)", leaf.id == 1 && step >= 3 ? Theme.warn : TokenPalette.keyword, bold: leaf.id == 1 && step >= 3)
        }
        .padding(5 * k)
        .framed(rect, alignment: .topLeading)
        .background(shape.fill(TokenPalette.identifier.opacity(0.06)).framed(rect))
        .overlay(shape.strokeBorder(full || new ? Theme.warn : TokenPalette.identifier.opacity(0.6), style: StrokeStyle(lineWidth: full || new ? 1.75 : 1, dash: full ? [4, 3] : [])).framed(rect))
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    /// The leaves that don't change appear narrow, filled from bottom to top.
    private func stub(_ leaf: IntIndex.Leaf, _ rect: CGRect) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return ZStack(alignment: .bottom) {
            shape.fill(Theme.fill)
            shape.fill(TokenPalette.identifier.opacity(0.3)).frame(height: rect.height * CGFloat(leaf.items) / CGFloat(IntIndex.capacity))
            text("\(leaf.id)", Theme.text, bold: true).padding(.bottom, 3)
        }
        .framed(rect)
    }

    private struct Half { let id: Int, rect: CGRect, tint: Color }

    /// Leaf 1's keys in two bars: those that stay and those that move.
    private func halves(_ place: Places) -> [Half] {
        let one = index.leaves[0], moved = story.after.leaves[1].keys.count
        let stays = step >= 3 ? one.keys.count : one.keys.count - moved
        func bar(_ rect: CGRect, from: Int, _ count: Int) -> CGRect {
            let unit = (rect.width - 10 * k) / CGFloat(IntIndex.capacity)
            return CGRect(x: rect.minX + 5 * k + CGFloat(from) * unit, y: rect.minY + (5 + 13 + 2) * k, width: CGFloat(count) * unit, height: 16 * k)
        }
        let home = place.wide[0].rect, away = step >= 3 ? place.wide[1].rect : home
        // The sibling doesn't change: its bar just follows the leaf.
        let next = index.leaves.first { $0.id == 2 }!, place2 = place.wide.first { $0.leaf.id == 2 }!.rect
        return [
            Half(id: 2, rect: bar(place2, from: 0, next.keys.count), tint: TokenPalette.identifier.opacity(0.55)),
            Half(id: 0, rect: bar(home, from: 0, stays), tint: TokenPalette.identifier),
            Half(id: 1, rect: bar(away, from: step >= 3 ? 0 : stays, moved), tint: step >= 2 ? Theme.warn : TokenPalette.identifier),
        ]
    }

    private func text(_ text: String, _ color: Color, bold: Bool = false) -> some View {
        Text(verbatim: text)
            .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: bold ? .semibold : .regular).monospacedDigit())
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.9)
            .frame(height: 13 * k)
    }

    private func chip(_ text: String, _ tint: Color) -> some View {
        Text(verbatim: text)
            .font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var spoken: String {
        let leaves = index.leaves.map { leaf in
            lang.t("block \(leaf.id): keys \(leaf.keys.first!) to \(leaf.keys.last!), \(leaf.keys.count) of them", "bloco \(leaf.id): chaves de \(leaf.keys.first!) a \(leaf.keys.last!), \(leaf.keys.count)")
                + (leaf.high.map { ", high key \($0)" } ?? "")
        }
        return lang.t("Leaves from left to right. ", "Folhas da esquerda para a direita. ") + leaves.joined(separator: "; ")
    }

    /// Where each thing goes. The first three leaves are wide; the others, just a mark for each.
    private struct Places {
        struct Entry: Identifiable { let leaf: Int, text: String, rect: CGRect; var id: Int { leaf } }
        let width: CGFloat
        var parent = CGRect.zero
        var entries: [Entry] = []
        var wide: [(leaf: IntIndex.Leaf, rect: CGRect)] = []
        var thin: [(leaf: IntIndex.Leaf, rect: CGRect)] = []
        var links: [(Int, CGRect)] = []

        /// - taught: the parent already knows all the leaves.
        init(width: CGFloat, k: CGFloat, index: IntIndex, taught: Bool) {
            self.width = width
            let open = index.leaves.count - 4, top = 98 * k, gap = 13 * k, thinGap = 6 * k, stub = 16 * k
            let room = width - 3 * gap - 3 * thinGap - 4 * stub
            let leaf = min(room / 3, 132 * k)
            var x = (width - CGFloat(open) * (leaf + gap) - 4 * stub - 3 * thinGap) / 2
            for (i, item) in index.leaves.enumerated() {
                let isWide = i < open, rect = CGRect(x: x, y: top, width: isWide ? leaf : stub, height: 88 * k)
                if isWide { wide.append((item, rect)) } else { thin.append((item, rect)) }
                x = rect.maxX + (isWide ? gap : thinGap)
                if isWide { links.append((item.id, CGRect(x: rect.maxX + 1.5, y: rect.midY - 4, width: gap - 3, height: 8))) }
            }
            let known = index.leaves.enumerated().filter { taught || $0.element.id != 8 }
            let chip = min((width - 8 * k) / CGFloat(index.leaves.count) - 4 * k, 50 * k)
            let total = CGFloat(known.count) * (chip + 4 * k) + 4 * k
            parent = CGRect(x: (width - total) / 2, y: 18 * k, width: total, height: 28 * k)
            for (n, (i, item)) in known.enumerated() {
                let rect = CGRect(x: parent.minX + 4 * k + CGFloat(n) * (chip + 4 * k), y: parent.minY + 4 * k, width: chip, height: 20 * k)
                entries.append(Entry(leaf: item.id, text: i == 0 ? "−∞" : "\(index.leaves[i - 1].high!)", rect: rect))
            }
            // Before the parent knows about leaf 8, the next separator is still leaf 2's.
        }

        func top(of leaf: Int) -> CGPoint {
            let rect = (wide + thin).first { $0.leaf.id == leaf }!.rect
            return CGPoint(x: rect.midX, y: rect.minY)
        }
    }
}

private struct ArrivalOrder: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var stop = IndexGrowth.stops.firstIndex(of: 2000)!

    var body: some View {
        let ordered = IndexGrowth.ascending.moments[stop], shuffled = IndexGrowth.shuffled.moments[stop]
        VStack(spacing: 16) {
            StopSlider(name: lang.t("Keys that have arrived", "Chaves que já entraram"), value: Numbers.integer(ordered.count, language: lang), stop: $stop, count: IndexGrowth.stops.count)
            VStack(spacing: 14) {
                row(lang.t("In order", "Em ordem"), ordered)
                row(lang.t("Shuffled", "Embaralhadas"), shuffled)
            }
            .animation(still ? nil : .smooth(duration: 0.3), value: stop)
            FigureNote(note(ordered, shuffled), reserving: IndexGrowth.stops.indices.map { note(IndexGrowth.ascending.moments[$0], IndexGrowth.shuffled.moments[$0]) }, lines: .center)
                .frame(maxWidth: 560)
        }
    }

    private func row(_ title: String, _ moment: IndexGrowth.Moment) -> some View {
        let leaves = moment.index.leaves, percent = Int((moment.index.fill * 100).rounded())
        let count = leaves.count == 1 ? lang.t("1 leaf", "1 folha") : lang.t("\(leaves.count) leaves", "\(leaves.count) folhas")
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                FigureTitle(title)
                Text(verbatim: "\(count) · " + lang.t("\(percent)% full", "\(percent)% cheias"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
            }
            HStack(alignment: .bottom, spacing: 2.5) {
                ForEach(Array(leaves.enumerated()), id: \.element.id) { i, leaf in
                    let newest = i == moment.newest
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Theme.fill)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill((newest ? Theme.warn : TokenPalette.identifier).opacity(newest ? 0.85 : 0.55))
                            .frame(height: 58 * scale.figureScale * CGFloat(leaf.items) / CGFloat(IntIndex.capacity))
                    }
                    .frame(minWidth: 4, maxWidth: 24, minHeight: 58 * scale.figureScale, maxHeight: 58 * scale.figureScale)
                }
            }
            .frame(maxWidth: 520)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(count), " + lang.t("\(percent)% full", "\(percent)% cheias"))
    }

    private func note(_ ordered: IndexGrowth.Moment, _ shuffled: IndexGrowth.Moment) -> String {
        if ordered.count <= IntIndex.capacity {
            return lang.t("One leaf holds everything, and it is also the root. It has room for 407 keys.", "Uma folha guarda tudo, e ela é também a raiz. Cabem 407 chaves.")
        }
        if ordered.count == IntIndex.capacity + 1 {
            return lang.t("Key 408 splits the leaf. There was no parent to receive the separator, so one is born, and the tree grows upward.",
                          "A chave 408 divide a folha. Não havia pai para receber a separadora, então nasce um, e a árvore cresce para cima.")
        }
        let extra = shuffled.index.leaves.count - ordered.index.leaves.count
        guard extra > 0 else {
            return lang.t("The same number of leaves so far. In orange, the leaf born in the last split.", "Por enquanto, o mesmo número de folhas. Em laranja, a folha que nasceu na última divisão.")
        }
        return lang.t("In orange, the leaf born in the last split. In order, only the last one splits, and each one left behind stays 90% full. Shuffled, any leaf splits, down the middle: \(extra) more for the same keys.",
                      "Em laranja, a folha que nasceu na última divisão. Em ordem, só a última se divide, e cada uma que fica para trás continua 90% cheia. Embaralhadas, qualquer folha se divide, ao meio: \(extra) a mais para as mesmas chaves.")
    }
}

/// A horizontal arrow, as wide as the gap between two leaves.
private struct Arrow: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.move(to: CGPoint(x: rect.maxX - 4, y: rect.midY - 3.5))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.midY + 3.5))
        }
    }
}
