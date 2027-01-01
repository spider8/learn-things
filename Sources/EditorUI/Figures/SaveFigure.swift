import EditorCore
import LearnCore
import LearnUI
import SwiftUI

/// Two ways of saving on the same timeline, and what the disk has if the power goes out at the
/// chosen instant.
struct SafeSaveFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var dragged = 0.42
    @State private var synced = true

    private var time: Double { photographed.map { Double($0) / 10 } ?? dragged }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            timeline
            TileGrid(minimum: 270) {
                disk(SaveSketch(.over, at: time, synced: synced))
                disk(SaveSketch(.beside, at: time, synced: synced))
            }
            Toggle(isOn: $synced) { FigureNote(lang.t("`fsync` after each `write`", "`fsync` depois de cada `write`"), color: Theme.text) }
                .toggleStyle(.checkbox)
                .figureControls()
        }
        .motionSafeAnimation(.easeOut(duration: 0.12), value: time)
        .motionSafeAnimation(.easeOut(duration: 0.18), value: synced)
    }

    // MARK: The timeline

    private var timeline: some View {
        let s = scale.figureScale, bar = 30 * s, bolt = 24 * s
        return VStack(alignment: .leading, spacing: 6) {
            Color.clear.frame(height: bolt)
            FigureNote(name(.over), color: Theme.text)
            track(.over, height: bar)
            FigureNote(name(.beside), color: Theme.text).padding(.top, 4)
            track(.beside, height: bar)
        }
        .overlay {
            GeometryReader { area in
                let x = time * area.size.width
                Path { path in
                    path.move(to: CGPoint(x: x, y: bolt))
                    path.addLine(to: CGPoint(x: x, y: area.size.height))
                }
                .stroke(Theme.fail, lineWidth: 2)
                Image(systemName: "bolt.fill")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: bolt, height: bolt)
                    .background(Color(hex: 0xC4302B), in: .circle)
                    .position(x: min(max(x, bolt / 2), area.size.width - bolt / 2), y: bolt / 2)
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { dragged = min(max($0.location.x / area.size.width, 0), 1) })
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Moment of the outage", "Momento da queda de luz"))
        .accessibilityValue("\(Int(time * 100))%")
        .accessibilityAdjustableAction { dragged = min(max(dragged + ($0 == .increment ? 0.1 : -0.1), 0), 1) }
    }

    private func name(_ way: SaveSketch.Way) -> String {
        way == .over ? lang.t("Write over the file", "Escrever por cima") : lang.t("A file beside it, then a rename", "Arquivo ao lado e troca de nome")
    }

    /// Each way's system calls, one per stretch of the timeline. An empty one is waiting.
    private func calls(_ way: SaveSketch.Way) -> [(name: String, tint: Color)] {
        switch way {
        case .over: [("open", FigureInk.verb), ("write", FigureInk.added), (synced ? "fsync" : "", synced ? FigureInk.object : .clear), ("", .clear)]
        case .beside: [("write", FigureInk.added), (synced ? "fsync" : "", synced ? FigureInk.object : .clear), ("rename", FigureInk.verb), ("", .clear)]
        }
    }

    private func track(_ way: SaveSketch.Way, height: CGFloat) -> some View {
        let ends = [0] + SaveSketch.ends(way) + [1], calls = calls(way)
        return GeometryReader { area in
            ForEach(calls.indices, id: \.self) { i in
                let width = max((ends[i + 1] - ends[i]) * area.size.width - 2, 0)
                call(calls[i].name, calls[i].tint).frame(width: width, height: height).offset(x: ends[i] * area.size.width)
            }
        }
        .frame(height: height)
    }

    private func call(_ name: String, _ tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(name)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(0.15), in: shape)
            .overlay(shape.strokeBorder(name.isEmpty ? Theme.hairline : tint.opacity(0.5)))
    }

    // MARK: The disk after powering back on

    private func disk(_ save: SaveSketch) -> some View {
        let verdict = verdict(save)
        return FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                FigureTitle(name(save.way))
                file("notes.txt", save.file, ghost: save.file == nil)
                file("notes.txt.new", save.asideIsCertain ? save.aside : nil, ghost: save.aside != nil && !save.asideIsCertain).opacity(save.aside == nil ? 0 : 1)
                Label {
                    FigureNote(verdict.text, color: verdict.tint, reserving: verdicts)
                } icon: {
                    Image(systemName: verdict.symbol).accessibilityRemoveTraits(.isSelected).foregroundStyle(verdict.tint).font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func file(_ name: String, _ content: SaveSketch.File?, ghost: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 4) {
            Text(name).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
            GeometryReader { area in
                HStack(spacing: 0) {
                    Rectangle().fill(FigureInk.original.opacity(0.55)).frame(width: area.size.width * (content?.old ?? 0))
                    Rectangle().fill(FigureInk.added.opacity(0.55)).frame(width: area.size.width * (content?.new ?? 0))
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 18 * scale.figureScale)
            .overlay { if ghost { Image(systemName: "questionmark").foregroundStyle(Theme.warn).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold)) } }
            .overlay(alignment: .leading) {
                if let content, content.whole {
                    Text(content.old == 1 ? lang.t("old text", "texto velho") : lang.t("new text", "texto novo"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.text).padding(.leading, 7)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(content == nil || content?.whole == true ? Theme.hairline : Theme.fail.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: content?.whole == true ? [] : [4, 3])))
        }
    }

    private typealias Verdict = (text: String, tint: Color, symbol: String)

    private func verdict(_ save: SaveSketch) -> Verdict {
        guard let file = save.file else { return (save.way == .over ? unwritten : unknown, Theme.warn, "questionmark.circle") }
        if file.old == 1 { return (old, Theme.pass, "checkmark.circle") }
        if file.new == 1 { return (new, Theme.pass, "checkmark.circle") }
        return (file.new < 0.04 ? empty : partial, Theme.fail, "xmark.octagon")
    }

    private var verdicts: [String] { [old, new, empty, partial, unknown, unwritten] }
    private var old: String { lang.t("The old text, whole.", "O texto velho, inteiro.") }
    private var new: String { lang.t("The new text, whole.", "O texto novo, inteiro.") }
    private var empty: String { lang.t("Empty: the old text is gone and the new one has not arrived.", "Vazio: o velho já foi, e o novo não chegou.") }
    private var partial: String { lang.t("A piece of the new text. The old one is gone.", "Um pedaço do novo. O velho não existe mais.") }
    private var unwritten: String { lang.t("No way to know: the text may still be only in the system's memory.", "Não dá para saber: o texto pode estar ainda só na memória do sistema.") }
    private var unknown: String { lang.t("No way to know: the new name may reach the disk before the content.", "Não dá para saber: o nome novo pode chegar ao disco antes do conteúdo.") }
}
