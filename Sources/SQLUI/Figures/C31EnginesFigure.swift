import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A value that doesn't fit in the column, and what each database does with it.
struct EnginesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var story = FourEngines(.letterO)

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("The value", "O valor"), selection: $story.input, options: FourEngines.Input.allCases.map { ($0, "\($0.literal) → \($0.type)") })
                FlowLayout(spacing: 8) {
                    FlagChip(name: "MySQL: sql_mode = ''", isOn: $story.looseMySQL, tint: Theme.fail)
                    FlagChip(name: "SQLite: STRICT", isOn: $story.strictSQLite, tint: Theme.pass)
                }
            }
            Text(verbatim: "INSERT INTO t (v) VALUES (\(story.input.literal))").font(.system(size: max(12.5 * k, 11), weight: .medium, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.85)
            VStack(spacing: 6) { ForEach(FourEngines.Engine.allCases, id: \.self, content: row) }.frame(maxWidth: 520 * k)
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.25), value: story)
    }

    private func row(_ engine: FourEngines.Engine) -> some View {
        let outcome = story.outcome(engine), shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let (tint, icon, verb, value): (Color, String, String, String) = switch outcome {
        case .refused(let code): (Theme.pass, "xmark.octagon", lang.t("refuses", "recusa"), code.map { lang.t("error ", "erro ") + $0 } ?? lang.t("error", "erro"))
        case .changed(let value): (Theme.fail, "pencil.and.scribble", lang.t("changes", "muda"), value)
        case .kept(let value): (Theme.warn, "tray.and.arrow.down", lang.t("keeps as is", "guarda como veio"), value)
        }
        return HStack(spacing: 8) {
            Text(verbatim: engine.rawValue).fontWeight(.semibold).frame(width: 82 * k, alignment: .leading)
            Label(verb, systemImage: icon).labelStyle(.titleAndIcon).foregroundStyle(tint).fontWeight(.medium).fixedSize()
            Spacer(minLength: 4)
            Text(verbatim: value).font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold, design: .monospaced)).lineLimit(2).multilineTextAlignment(.trailing)
        }
        .font(.system(size: max(12 * k, 11)))
        .padding(.horizontal, 10).frame(height: 38 * k)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
        .accessibilityElement(children: .combine)
    }

    private var note: String {
        let all = Self.notes(lang)
        if story.looseMySQL { return all[1] }
        guard story.strictSQLite else { return all[0] }
        if case .refused = story.outcome(.sqlite) { return all[3] }
        return story.input == .longText ? all[2] : all[4]
    }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("Whoever refuses loses the row and finds out right away. SQLite keeps the value as it came, and the surprise is left for whoever reads it later.",
                "Quem recusa perde a linha e fica sabendo na hora. O SQLite guarda o valor como veio, e a surpresa fica para quem ler depois."),
         lang.t("Without strict mode MySQL records **something else** and sends a warning that almost no application reads. It's the only answer that leaves no trace of the original value.",
                "Sem o modo estrito, o MySQL grava **outra coisa** e manda um aviso que quase nenhuma aplicação lê. É a única resposta que não deixa rastro do valor original."),
         lang.t("`STRICT` checks the type, not the length. The column has to be `TEXT`, because `varchar(10)` doesn't exist there, and the long name still goes in.",
                "`STRICT` confere o tipo, e não o tamanho. A coluna tem de ser `TEXT`, porque lá não existe `varchar(10)`, e o nome comprido continua entrando."),
         lang.t("Now all four refuse: the row is lost, and whoever sent it finds out right away. `STRICT` is chosen when the table is created, one table at a time.",
                "Agora os quatro recusam: a linha se perde, e quem a mandou fica sabendo na hora. O `STRICT` se escolhe ao criar a tabela, uma por uma."),
         lang.t("`STRICT` checks the type, and there are only a few: an `INT` has no `smallint` range, and a date is a `TEXT` that nobody checks against the calendar. The value still goes in.",
                "`STRICT` confere o tipo, e lá há poucos: um `INT` não tem a faixa do `smallint`, e uma data é um `TEXT` que ninguém confere no calendário. O valor continua entrando.")]
    }
}
