import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// O mapa por dentro: do hash ao grupo, da etiqueta à chave.
enum MapFigures: String, FigureGroup {
    case mapLookup = "map-lookup"
    case mapGrowth = "map-growth"
    case mapShared = "map-shared"

    var body: some View {
        switch self {
        case .mapLookup: MapLookupFigure()
        case .mapGrowth: MapGrowthFigure()
        case .mapShared: MapSharedFigure()
        }
    }
}

/// A cor dos bits que escolhem o grupo e a dos que viram etiqueta.
private let groupTint = TokenPalette.identifier
private let tagTint = TokenPalette.number

// MARK: Os grupos

/// O que uma casa mostra num passo da busca.
private enum SlotMark: Equatable {
    case idle, dim, tagMatch, wrongKey, rightKey, tracked
}

/// A tabela inteira: grupos de oito casas, com a etiqueta em cima e a chave embaixo.
private struct MapTable: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: MapSketch
    var chosen: Int?
    var numbered = true
    let moving: Namespace.ID
    let mark: (MapSketch.Place) -> SlotMark

    var body: some View {
        ViewThatFits(in: .horizontal) {
            table(columns: 4)
            table(columns: 2)
        }
    }

    private func table(columns: Int) -> some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach(0..<(sketch.groups.count + 1) / 2, id: \.self) { row in
                GridRow {
                    ForEach(sketch.groups.indices.filter { $0 / 2 == row }, id: \.self) { index in
                        group(index, columns: columns)
                    }
                }
            }
        }
        .fixedSize()
    }

    private func group(_ index: Int, columns: Int) -> some View {
        let off = chosen != nil && chosen != index
        return VStack(alignment: .leading, spacing: 5) {
            Text(lang.t("group \(index)", "grupo \(index)"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(chosen == index ? groupTint : Theme.secondary)
                .opacity(numbered ? 1 : 0)
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0..<MapSketch.slotsPerGroup / columns, id: \.self) { row in
                    GridRow {
                        ForEach(0..<columns, id: \.self) { column in
                            slot(MapSketch.Place(group: index, slot: row * columns + column))
                        }
                    }
                }
            }
        }
        .padding(7)
        .tintedBox(groupTint, lit: chosen == index, radius: 10)
        .opacity(off ? 0.4 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Group \(index)", "Grupo \(index)"))
        .accessibilityValue(sketch.groups[index].compactMap { $0?.key }.joined(separator: ", "))
    }

    private func slot(_ place: MapSketch.Place) -> some View {
        let s = scale.figureScale
        let size = CGSize(width: 66 * s, height: 36 * s)
        return ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Theme.tertiary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            if let entry = sketch.groups[place.group][place.slot] {
                card(entry, mark(place)).matchedGeometryEffect(id: entry.key, in: moving)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func card(_ entry: MapSketch.Slot, _ mark: SlotMark) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let tint: Color = switch mark {
        case .idle, .dim: Theme.tertiary
        case .tagMatch: tagTint
        case .wrongKey: Theme.fail
        case .rightKey: Theme.pass
        case .tracked: groupTint
        }
        let lit = mark != .idle && mark != .dim
        return VStack(spacing: 0) {
            Text(verbatim: "\(entry.tag)")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(tagTint)
            Text(verbatim: entry.key)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: lit ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(Theme.text)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(lit ? tint.opacity(0.2) : Theme.fill, in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 0.9 : 0.5), lineWidth: lit ? 1.6 : 1))
        .overlay(alignment: .topTrailing) {
            if mark == .rightKey || mark == .wrongKey {
                Image(systemName: mark == .rightKey ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(tint)
                    .background(Theme.panel, in: Circle())
                    .offset(x: 4, y: -4)
            }
        }
        .opacity(mark == .dim ? 0.45 : 1)
    }
}

// MARK: Achar

private struct MapLookupFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var asked = 2

    var body: some View {
        let keys = MapSketch.asked(lang)
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                FigureNote("m[k]").fixedSize()
                FigurePicker(label: lang.t("Key to look up", "Chave a procurar"), selection: $asked, options: keys.indices.map { ($0, keys[$0]) })
            }
            LookupSteps(key: keys[asked], sketch: Self.table(lang)).id(keys[asked])
        }
    }

    static func table(_ lang: AppLanguage) -> MapSketch {
        var sketch = MapSketch(seed: MapSketch.seed(lang))
        for (key, value) in MapSketch.stock(lang) { sketch.insert(key, value) }
        return sketch
    }
}

private struct LookupSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var moving
    let key: String
    let sketch: MapSketch

    var body: some View {
        let search = sketch.search(key)
        FigureSteps(notes: notes(search)) { step in
            VStack(spacing: 14) {
                HashStrip(hash: search.hash, group: step >= 1 ? search.group : nil, showsTag: step >= 2)
                MapTable(sketch: sketch, chosen: step >= 1 ? search.group : nil, moving: moving) { mark($0, step: step, search) }
                HStack(spacing: 30) {
                    CountLabel(value: step >= 3 ? "\(search.matches.count)" : "0", name: lang.t("whole keys compared", "chaves inteiras comparadas"))
                    CountLabel(value: "\(search.found == nil ? sketch.count : listPosition)", name: lang.t("in a list, one by one", "numa lista, uma a uma"), tint: Theme.warn)
                }
                result(search).opacity(step == 4 ? 1 : 0)
            }
        }
    }

    /// Quantas comparações uma busca na lista faria até a chave.
    private var listPosition: Int { (MapSketch.stock(lang).firstIndex { $0.key == key } ?? sketch.count - 1) + 1 }

    private func result(_ search: MapSketch.Search) -> some View {
        let found = search.found != nil
        return Text(verbatim: "\(search.value), \(found)")
            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(found ? Theme.pass : Theme.warn)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .tintedBox(found ? Theme.pass : Theme.warn)
            .accessibilityLabel(lang.t("Result: value \(search.value), ok \(found)", "Resultado: valor \(search.value), ok \(found)"))
    }

    private func mark(_ place: MapSketch.Place, step: Int, _ search: MapSketch.Search) -> SlotMark {
        guard step >= 2, place.group == search.group else { return .idle }
        guard search.matches.contains(place.slot) else { return .dim }
        if step == 2 { return .tagMatch }
        return place.slot == search.found ? .rightKey : .wrongKey
    }

    private func notes(_ search: MapSketch.Search) -> [String] {
        let tag = MapSketch.tag(search.hash)
        let matches = search.matches.count
        return [
            lang.t("The key `\(key)` goes through the hash function and becomes a 64-bit number. The same key always gives the same number.",
                   "A chave `\(key)` passa pela função de hash e vira um número de 64 bits. A mesma chave dá sempre o mesmo número."),
            lang.t("The top 57 bits pick the group. The other groups aren't even looked at.", "Os 57 bits de cima escolhem o grupo. Os outros grupos nem são olhados."),
            matches == 0
                ? lang.t("The bottom 7 bits are the tag, \(tag). Go compares it with all eight tags at once, and none is equal.", "Os 7 bits de baixo são a etiqueta, \(tag). O Go a compara com as oito de uma vez, e nenhuma é igual.")
                : lang.t("The bottom 7 bits are the tag, \(tag). Go compares it with all eight tags at once, and one is equal.", "Os 7 bits de baixo são a etiqueta, \(tag). O Go a compara com as oito de uma vez, e uma é igual."),
            matches == 0
                ? lang.t("With no equal tag, there is no key to compare.", "Sem etiqueta igual, não há chave nenhuma para comparar.")
                : search.found == nil
                    ? lang.t("Same tag, but another key: a coincidence, which happens once in 128. The full comparison rules it out.", "Mesma etiqueta, mas outra chave: uma coincidência, que acontece 1 vez em 128. A comparação inteira a descarta.")
                    : lang.t("Only there is the whole key compared, and it is the one.", "Só ali a chave inteira é comparada, e é ela."),
            search.found == nil
                ? lang.t("The group has an empty slot: if the key existed, it would be here. The answer is zero and `false`.", "O grupo tem casa vazia: se a chave existisse, estaria aqui. A resposta é zero e `false`.")
                : lang.t("The value is next to the key. It took one comparison, whatever the size of the map.", "O valor está junto da chave. Bastou uma comparação, seja qual for o tamanho do mapa."),
        ]
    }


}

/// Os 64 bits do hash: cheios os que valem 1, e uma cor para cada uso.
private struct HashStrip: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let hash: UInt64
    let group: Int?
    let showsTag: Bool

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 5) {
            HStack(spacing: 1.5) {
                ForEach(0..<64, id: \.self) { index in
                    let one = hash >> UInt64(63 - index) & 1 == 1
                    let tint = index < 57 ? groupTint : tagTint
                    let used = index < 57 ? group != nil : showsTag
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(one ? (used ? tint : Theme.secondary) : (used ? tint : Theme.tertiary).opacity(0.25))
                        .frame(maxWidth: 7 * s)
                        .frame(height: 18 * s)
                        .padding(.leading, index == 57 ? 6 : 0)
                }
            }
            HStack {
                caption(lang.t("57 bits: group \(group.map(String.init) ?? "")", "57 bits: grupo \(group.map(String.init) ?? "")"), tint: groupTint).opacity(group == nil ? 0 : 1)
                Spacer(minLength: 8)
                caption(lang.t("7 bits: tag \(MapSketch.tag(hash))", "7 bits: etiqueta \(MapSketch.tag(hash))"), tint: tagTint).opacity(showsTag ? 1 : 0)
            }
        }
        // 64 casas de 7, os vãos e a folga antes da etiqueta.
        .frame(maxWidth: 448 * s + 101)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("64-bit hash", "Hash de 64 bits"))
        .accessibilityValue(group.map { lang.t("group \($0), tag \(MapSketch.tag(hash))", "grupo \($0), etiqueta \(MapSketch.tag(hash))") } ?? "")
    }

    private func caption(_ text: String, tint: Color) -> some View {
        Text(text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).fixedSize()
    }
}

// MARK: Crescer

private struct MapGrowthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var moving
    @Namespace private var reserved
    @State private var count = 8

    private func table(_ count: Int) -> MapSketch {
        var sketch = MapSketch(seed: MapSketch.seed(lang))
        for (key, value) in MapSketch.stock(lang).prefix(count) { sketch.insert(key, value) }
        return sketch
    }

    var body: some View {
        let stock = MapSketch.stock(lang), sketch = table(count), tracked = stock[0].key
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Button(lang.t("Store one more", "Guardar mais um")) { set(count + 1) }.disabled(count == stock.count)
                Button { set(8) } label: { Image(systemName: "arrow.counterclockwise") }
                    .help(lang.t("Start over", "Recomeçar"))
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
                    .disabled(count == 8)
            }
            .controlSize(.small)
            ZStack {
                MapTable(sketch: table(stock.count), moving: reserved) { _ in .idle }.hidden().accessibilityHidden(true)
                MapTable(sketch: sketch, numbered: sketch.groups.count > 1, moving: moving) { place in
                    place == sketch.place(of: tracked) ? .tracked : .idle
                }
            }
            HStack(spacing: 26) {
                CountLabel(value: "\(count)", name: lang.t("pairs stored", "pares guardados"))
                CountLabel(value: "\(sketch.groups.count * MapSketch.slotsPerGroup)", name: lang.t("slots", "casas"))
                CountLabel(value: "\(sketch.limit)", name: lang.t("fit before it grows", "cabem antes de crescer"), tint: count == sketch.limit ? Theme.warn : Theme.text)
            }
            FigureNote(note(count, tracked), reserving: (8...stock.count).map { note($0, tracked) }, lines: .center).frame(maxWidth: 560)
        }
    }

    private func set(_ value: Int) {
        withAnimation(still ? nil : .smooth(duration: 0.6)) { count = value }
    }

    private func note(_ count: Int, _ tracked: String) -> String {
        let sketch = table(count), before = table(count - 1)
        let last = MapSketch.stock(lang)[count - 1].key
        let where_ = sketch.place(of: tracked)!
        if sketch.groups.count > before.groups.count {
            return lang.t("`\(last)` didn't fit. The table went from \(before.groups.count * 8) to \(sketch.groups.count * 8) slots, and every key was placed again: `\(tracked)` is now in group \(where_.group), slot \(where_.slot + 1).",
                          "O `\(last)` não coube. A tabela foi de \(before.groups.count * 8) para \(sketch.groups.count * 8) casas, e todas as chaves foram postas de novo: o `\(tracked)` agora está no grupo \(where_.group), casa \(where_.slot + 1).")
        }
        if count == sketch.limit {
            return count == 8
                ? lang.t("Eight pairs fill a single group. The next one won't fit.", "Oito pares enchem um grupo só. O próximo não cabe.")
                : lang.t("\(count) pairs in \(sketch.groups.count * 8) slots is 7/8. The next one makes the table grow.", "\(count) pares em \(sketch.groups.count * 8) casas são 7/8. O próximo faz a tabela crescer.")
        }
        return lang.t("`\(last)` went to the group its hash picks. `\(tracked)` stayed where it was.", "O `\(last)` foi para o grupo que o hash dele manda. O `\(tracked)` ficou onde estava.")
    }
}

// MARK: Compartilhar

private struct MapSharedFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let points = lang.t("points", "pontos"), alias = lang.t("alias", "copia"), other = lang.t("other", "outra")
        let program = FigureProgram.mapShared(lang), lines = program.output.components(separatedBy: "\n")
        ProgramPlayer(program.code, steps: [
            .init(line: 1, memory: "main\n  \(points): -> m1\nheap\n  m1: [Ana:10]",
                  note: lang.t("The map lives on the heap. The variable `\(points)` holds only the pointer to it.", "O mapa mora no heap. A variável `\(points)` guarda só o ponteiro para ele.")),
            .init(line: 2, memory: "main\n  \(points): -> m1\n  \(alias): -> m1\nheap\n  m1: [Ana:10]",
                  note: lang.t("The assignment copies the pointer, not the pairs: two variables, one map.", "A atribuição copia o ponteiro, e não os pares: duas variáveis, um mapa.")),
            .init(line: 3, memory: "main\n  \(points): -> m1\n  \(alias): -> m1\nheap\n  m1: [Ana:10 Carla:3]",
                  note: lang.t("The write through `\(alias)` shows up in `\(points)` too, because it is the same map.", "A escrita por `\(alias)` aparece também em `\(points)`, porque o mapa é o mesmo.")),
            .init(line: 4, memory: "main\n  \(points): -> m1\n  \(alias): -> m1\n  \(other): -> m2\nheap\n  m1: [Ana:10 Carla:3]\n  m2: [Ana:10 Carla:3]",
                  note: lang.t("`maps.Clone` creates a second map and copies the pairs into it.", "O `maps.Clone` cria um segundo mapa e copia os pares para ele.")),
            .init(line: 5, memory: "main\n  \(points): -> m1\n  \(alias): -> m1\n  \(other): -> m2\nheap\n  m1: [Ana:10 Carla:3]\n  m2: [Ana:0 Carla:3]",
                  note: lang.t("From here on they are separate: only the second one changed.", "Daqui em diante eles são separados: só o segundo mudou.")),
            .init(line: 7, memory: "main\n  \(points): -> m1\n  \(alias): -> m1\n  \(other): -> m2\nheap\n  m1: [Ana:10 Carla:3]\n  m2: [Ana:0 Carla:3]", output: lines.joined(separator: "\n"),
                  note: lang.t("`Carla` got into the first one through `\(alias)`. The zero stayed in the second one.", "A `Carla` entrou no primeiro por `\(alias)`. O zero ficou só no segundo.")),
        ])
    }
}
