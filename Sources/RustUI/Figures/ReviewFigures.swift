import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// Uma linha de texto que vira um registro, ou para na primeira regra que quebra.
enum ReviewFigures: String, FigureGroup {
    case line = "line-to-record"

    var body: some View {
        switch self {
        case .line: LineFigure()
        }
    }
}

/// O que a função `ler` do capítulo faz com uma linha, uma verificação de cada vez.
nonisolated struct LineReading: Sendable {
    enum Station: Int, CaseIterable, Sendable { case split, trim, empty, parse }
    enum Outcome: Equatable, Sendable { case pass(name: String, number: String), done(name: String, value: Int), fail(String) }

    struct Stop: Sendable {
        let station: Station
        let outcome: Outcome
    }

    static func samples(_ lang: AppLanguage) -> [String] {
        lang == .pt ? [" Sol , 12 ", "Sol", ",doze", "Sol,doze", "Lua,1,2"] : [" Sol , 12 ", "Sol", ",twelve", "Sol,twelve", "Moon,1,2"]
    }

    static func errors(_ lang: AppLanguage) -> (comma: String, name: String, number: String) {
        lang == .pt ? ("SemVirgula", "NomeVazio", "Numero") : ("MissingComma", "EmptyName", "Number")
    }

    let line: String
    let stops: [Stop]

    init(_ line: String, _ lang: AppLanguage) {
        self.line = line
        let errors = Self.errors(lang)
        guard let comma = line.firstIndex(of: ",") else {
            stops = [Stop(station: .split, outcome: .fail(errors.comma))]
            return
        }
        let raw = (name: String(line[..<comma]), number: String(line[line.index(after: comma)...]))
        let name = raw.name.trimmingCharacters(in: .whitespaces)
        var stops = [Stop(station: .split, outcome: .pass(name: raw.name, number: raw.number)), Stop(station: .trim, outcome: .pass(name: name, number: raw.number))]
        if name.isEmpty {
            stops.append(Stop(station: .empty, outcome: .fail(errors.name)))
        } else {
            stops.append(Stop(station: .empty, outcome: .pass(name: name, number: raw.number)))
            let value = Int(raw.number.trimmingCharacters(in: .whitespaces))
            stops.append(Stop(station: .parse, outcome: value.map { .done(name: name, value: $0) } ?? .fail(errors.number)))
        }
        self.stops = stops
    }

    /// Como o `{:?}` do Rust escreve a resposta.
    var answer: String {
        switch stops.last!.outcome {
        case .done(let name, let value): "Ok((\"\(name)\", \(value)))"
        case .fail(let error): "Err(\(error))"
        case .pass: ""
        }
    }
}

private struct LineFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var index = 0

    var body: some View {
        let samples = LineReading.samples(lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Line", "Linha"), selection: $index, options: samples.enumerated().map { ($0.offset, "\"\($0.element)\"") })
            SameHeight(index, among: Array(samples.indices)) { index in
                let reading = LineReading(samples[index], lang)
                FigureSteps(notes: [start] + reading.stops.map { note($0, reading) }) { LineStage(reading: reading, reached: $0) }
            }
        }
    }

    private var start: String { lang.t("The line comes in as it is in the file, spaces and all.", "A linha entra como está no arquivo, com espaços e tudo.") }

    private func note(_ stop: LineReading.Stop, _ reading: LineReading) -> String {
        switch (stop.station, stop.outcome) {
        case (.split, .fail): lang.t("There is no comma. The first `?` returns, and nothing below runs.", "Não há vírgula. O primeiro `?` devolve, e nada do que está abaixo roda.")
        case (.split, .pass(_, let number)) where number.contains(","): lang.t("It cuts at the first comma only. The second one stays in the number.", "Ele corta só na primeira vírgula. A segunda fica no número.")
        case (.split, _): lang.t("The line becomes two slices of the same text. Nothing was copied.", "A linha vira duas fatias do mesmo texto. Nada foi copiado.")
        case (.trim, .pass(let name, _)) where name.isEmpty: lang.t("There was nothing before the comma, and there still isn't.", "Não havia nada antes da vírgula, e continua não havendo.")
        case (.trim, .pass(let name, _)) where reading.line.hasPrefix(name + ","): lang.t("There is no space at either end of the name, so the slice comes out the same.", "Não há espaço nas pontas do nome, e a fatia sai igual.")
        case (.trim, _): lang.t("The name loses the spaces at the ends: a smaller slice.", "O nome perde os espaços das pontas: uma fatia menor.")
        case (.empty, .fail): lang.t("The name is empty, and the function returns here. The number is bad too, but nobody looked at it.", "O nome está vazio, e a função devolve aqui. O número também é ruim, mas ninguém olhou para ele.")
        case (.empty, _): lang.t("There is a name. The line goes on.", "Há um nome. A linha segue.")
        case (.parse, .fail): lang.t("The text is not an integer. It is the last rule, and the only one this line breaks.", "O texto não é um inteiro. É a última regra, e a única que esta linha quebra.")
        case (.parse, _): lang.t("The text became a number, and the line became a record.", "O texto virou número, e a linha virou um registro.")
        }
    }
}

private struct LineStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let reading: LineReading
    let reached: Int

    var body: some View {
        VStack(spacing: 6) {
            FieldChip("\"\(reading.line)\"", tint: RoleInk.value, lit: true)
            ForEach(LineReading.Station.allCases, id: \.self) { station in
                row(station, station.rawValue < reached ? reading.stops[station.rawValue].outcome : nil)
            }
            ZStack {
                Mono("Ok((\"Sol\", 12))", size: 14, weight: .bold).hidden()
                if reached == reading.stops.count {
                    let good = if case .done = reading.stops.last!.outcome { true } else { false }
                    Mono(reading.answer, size: 14, color: good ? Theme.pass : Theme.fail, weight: .bold)
                }
            }
            .padding(.top, 4)
        }
    }

    private func row(_ station: LineReading.Station, _ outcome: LineReading.Outcome?) -> some View {
        let s = scale.figureScale, failed = if case .fail = outcome { true } else { false }
        let tint: Color = outcome == nil ? Theme.tertiary : failed ? Theme.fail : Theme.pass
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius)
        return HStack(spacing: 8) {
            Image(systemName: outcome == nil ? "circle.dashed" : failed ? "xmark.circle.fill" : "checkmark.circle.fill")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(tint)
                .accessibilityLabel(outcome == nil ? lang.t("not reached", "não chegou aqui") : failed ? lang.t("stops here", "para aqui") : lang.t("passes", "passa"))
            Mono(code(station), size: 11.5, color: outcome == nil ? Theme.secondary : Theme.text).frame(width: 150 * s, alignment: .leading)
            HStack(spacing: 5) {
                switch outcome {
                case .pass(let name, let number): FieldChip("\"\(name)\"", tint: RoleInk.shared, lit: true); FieldChip("\"\(number)\"", tint: RoleInk.value)
                case .done(let name, let value): FieldChip("\"\(name)\"", tint: RoleInk.shared, lit: true); FieldChip("\(value)", tint: RoleInk.value, lit: true)
                case .fail(let error): Mono(error, size: 12, color: Theme.fail, weight: .semibold)
                case nil: EmptyView()
                }
            }
            .frame(width: 134 * s, height: 24 * s, alignment: .leading)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(tint.opacity(outcome == nil ? 0 : 0.08), in: shape)
        .overlay(shape.strokeBorder(outcome == nil ? Theme.hairline : tint.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: outcome == nil ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func code(_ station: LineReading.Station) -> String {
        let name = lang.t("name", "nome"), number = lang.t("raw", "numero")
        return switch station {
        case .split: "split_once(',')?"
        case .trim: "\(name).trim()"
        case .empty: "\(name).is_empty()"
        case .parse: "\(number).trim().parse()"
        }
    }
}
