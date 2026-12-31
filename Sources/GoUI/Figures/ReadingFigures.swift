import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// The bucket of `Read` and the fields that become JSON.
enum ReadingFigures: String, FigureGroup {
    case bucket = "reader-buffer"
    case json = "json-fields"

    var body: some View {
        switch self {
        case .bucket: ReaderBufferFigure()
        case .json: JSONFieldsFigure()
        }
    }
}

// MARK: - The bucket

private struct ReaderBufferFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var bucket = 3
    @State private var delivery = 7

    var body: some View {
        let walk = ReadWalk(text: lang.t("one two", "um dois"), bucket: bucket, delivery: delivery)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                GoKnob(label: lang.t("size of the bucket", "tamanho do balde"), value: $bucket, range: 2...8, tint: GoInk.value)
                GoKnob(label: lang.t("arrives at a time", "chega de cada vez"), value: $delivery, range: 2...7, text: delivery == 7 ? lang.t("all", "tudo") : nil, tint: GoInk.function)
            }
            .frame(maxWidth: 400 * scale.figureScale)
            FigureSteps(notes: walk.steps.map { note($0, walk) }) { index in
                let step = walk.steps[index]
                SketchStage(program: walk.program.code, line: step.ended ? 6 : 4, sketch: sketch(step, walk), size: CGSize(width: 332, height: 156), spoken: note(step, walk),
                            output: walk.output(after: index + 1), outputs: [String(repeating: "7 \"\"\n", count: 4) + "0 \"\""])
            }
            .id([bucket, delivery])
        }
    }

    private func note(_ step: ReadWalk.Step, _ walk: ReadWalk) -> String {
        if step.ended {
            return lang.t("There is nothing left: `n` is 0 and `err` is `io.EOF`. The bucket still holds what the previous reads left.",
                          "Não há mais nada: `n` é 0 e `err` é `io.EOF`. No balde ficou o que as leituras de antes deixaram.")
        }
        if step.count == walk.bucket { return lang.t("The bucket came back full: `n` is \(step.count).", "O balde voltou cheio: `n` é \(step.count).") }
        let count = step.count, last = step.start + count == walk.text.count
        let why = switch (last, count) {
        case (true, 1): lang.t("Only 1 byte was left, less than fits.", "Só restava 1 byte, menos do que cabe.")
        case (true, _): lang.t("Only \(count) bytes were left, less than fits.", "Só restavam \(count) bytes, menos do que cabe.")
        case (false, 1): lang.t("Only 1 byte had arrived, and `Read` doesn't wait to fill the bucket.", "Só 1 byte tinha chegado, e o `Read` não espera encher o balde.")
        case (false, _): lang.t("Only \(count) bytes had arrived, and `Read` doesn't wait to fill the bucket.", "Só \(count) bytes tinham chegado, e o `Read` não espera encher o balde.")
        }
        let old = step.bucket[count...].contains { $0 != nil }
        return why + (old ? lang.t(" The rest of the bucket is old: only `b[:n]` counts.", " O resto do balde é velho: só vale `b[:n]`.") : "")
    }

    private func sketch(_ step: ReadWalk.Step, _ walk: ReadWalk) -> Sketch {
        var sketch = Sketch()
        let pitch: CGFloat = 38, left: CGFloat = 8
        func visible(_ character: Character) -> String { character == " " ? "␣" : String(character) }
        sketch.labels = [
            .init(id: "source", text: lang.t("source", "fonte"), at: CGPoint(x: left, y: 8), anchor: .leading, size: 11.5),
            .init(id: "bucket", text: "b", at: CGPoint(x: left + CGFloat(walk.bucket) * pitch + 2, y: 102), anchor: .leading, tint: Theme.text, size: 14, strong: true, mono: true),
        ]
        for (i, character) in walk.text.enumerated() {
            let now = (step.start..<step.start + step.count).contains(i)
            sketch.cells.append(.init(id: "source-\(i)", text: visible(character), rect: CGRect(x: left + CGFloat(i) * pitch, y: 22, width: 34, height: 32), tint: GoInk.function, look: now ? .lit : i < step.start ? .dim : .plain, size: 15))
            // The end of each delivery.
            if walk.delivery < 7, (i + 1).isMultiple(of: walk.delivery), i < walk.text.count - 1 {
                sketch.wires.append(.init(id: "piece-\(i)", from: CGPoint(x: left + CGFloat(i + 1) * pitch - 2, y: 17), to: CGPoint(x: left + CGFloat(i + 1) * pitch - 2, y: 59), tint: GoInk.function, look: .hollow, tip: false))
            }
        }
        for (i, character) in step.bucket.enumerated() {
            let fresh = i < step.count
            sketch.cells.append(.init(id: "bucket-\(i)", text: character.map(visible) ?? "", rect: CGRect(x: left + CGFloat(i) * pitch, y: 86, width: 34, height: 32), look: fresh ? .lit : character == nil ? .hollow : .dim, size: 15))
        }
        if step.count > 0 {
            sketch.wires.append(.init(id: "pour", from: CGPoint(x: left + (CGFloat(step.start) + CGFloat(step.count) / 2) * pitch - 2, y: 57), to: CGPoint(x: left + CGFloat(step.count) / 2 * pitch - 2, y: 84), look: .lit, bend: .down))
        }
        sketch.labels.append(.init(id: "n", text: "n = \(step.count)", at: CGPoint(x: left, y: 142), anchor: .leading, tint: GoInk.value, size: 14, strong: true, mono: true))
        sketch.labels.append(.init(id: "err", text: "err = \(step.ended ? "io.EOF" : "nil")", at: CGPoint(x: left + 84, y: 142), anchor: .leading, tint: step.ended ? GoInk.now : Theme.secondary, size: 14, strong: step.ended, mono: true))
        return sketch
    }
}

// MARK: - Fields and keys

private struct JSONFieldsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen: [JSONField.Form] = [.tagged, .plain, .hidden]

    var body: some View {
        let forms = photographed == 1 ? [.tagged, .tagged, .tagged] : photographed == 2 ? [.hidden, .plain, .plain] : chosen
        let fields = JSONField.book(lang, forms)
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                GoSnippet.text("type Book struct {", 13 * scale.figureScale)
                ForEach(Array(fields.enumerated()), id: \.offset) { index, field in row(index, field) }
                GoSnippet.text("}", 13 * scale.figureScale)
            }
            .frame(maxWidth: 540 * scale.figureScale)
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "json.Marshal").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
                output(fields)
            }
            .frame(maxWidth: 540 * scale.figureScale, alignment: .leading)
            FigureNote(note(fields), reserving: notes, lines: .center).frame(maxWidth: 520)
        }
        .glides(forms, over: 0.3)
    }

    private func tint(_ index: Int) -> Color { [GoInk.text, GoInk.function, GoInk.type][index] }

    private func row(_ index: Int, _ field: JSONField) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous), gone = field.written == nil
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                declaration(field)
                Spacer(minLength: 12)
                choice(index, field)
            }
            VStack(alignment: .leading, spacing: 7) {
                declaration(field)
                choice(index, field)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background((gone ? GoInk.spare : tint(index)).opacity(gone ? 0.04 : 0.1), in: shape)
        .overlay(shape.strokeBorder((gone ? GoInk.spare : tint(index)).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: gone ? [4, 3] : [])))
    }

    /// Every line keeps the width of the widest, so the picker doesn't move with the choice.
    private func declaration(_ field: JSONField) -> some View {
        ZStack(alignment: .leading) {
            ForEach(JSONField.book(lang, [.tagged, .tagged, .tagged]), id: \.name) {
                GoSnippet.text($0.declared, 13 * scale.figureScale).fixedSize().hidden().accessibilityHidden(true)
            }
            GoSnippet.text(field.declared, 13 * scale.figureScale).fixedSize().contentTransition(.opacity)
        }
    }

    private func choice(_ index: Int, _ field: JSONField) -> some View {
        Picker(field.name, selection: Binding(get: { field.form }, set: { chosen[index] = $0 })) {
            Text(verbatim: lang.t("as is", "puro")).tag(JSONField.Form.plain)
            Text(verbatim: lang.t("tag", "tag")).tag(JSONField.Form.tagged)
            Text(verbatim: lang.t("lowercase", "minúscula")).tag(JSONField.Form.hidden)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .figureControls()
        .fixedSize()
    }

    /// The JSON, with each pair in the color of the field it came from.
    private func output(_ fields: [JSONField]) -> some View {
        let pairs = fields.enumerated().filter { $0.element.written != nil }
        return FlowLayout(spacing: 4) {
            Text(verbatim: "{")
            ForEach(Array(pairs.enumerated()), id: \.element.offset) { position, pair in
                Text(verbatim: "\"\(pair.element.written!)\":\(pair.element.value)" + (position < pairs.count - 1 ? "," : ""))
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(tint(pair.offset).opacity(0.2), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                    .fixedSize()
            }
            Text(verbatim: "}")
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
        .frame(maxWidth: .infinity, minHeight: 26 * scale.figureScale, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(JSONField.json(fields))
    }

    private var notes: [String] {
        [[.tagged, .plain, .hidden], [.hidden, .hidden, .hidden], [.tagged, .tagged, .tagged], [.plain, .plain, .plain]].map { (forms: [JSONField.Form]) in note(JSONField.book(lang, forms)) }
    }

    private func note(_ fields: [JSONField]) -> String {
        let hidden = fields.filter { $0.written == nil }
        if hidden.count == fields.count {
            return lang.t("All lowercase: the package sees no field at all, and the result is `{}`, with no error.", "Tudo em minúscula: o pacote não enxerga campo nenhum, e sai `{}`, sem erro.")
        }
        if let first = hidden.first {
            return lang.t("`\(first.name.lowercased())` belongs to your package only. `encoding/json` is another package: it doesn't see it, and gives no warning.",
                          "`\(first.name.lowercased())` é só do seu pacote. O `encoding/json` é outro pacote: não o enxerga, e não avisa.")
        }
        return fields.contains { $0.form == .tagged }
            ? lang.t("The tag gives the key. Without it, the key is the name of the field, with the capital letter.", "A tag dá a chave. Sem ela, a chave é o nome do campo, com a maiúscula.")
            : lang.t("With no tag, each key is the name of the field, with the capital letter.", "Sem tag nenhuma, cada chave é o nome do campo, com a maiúscula.")
    }
}
