import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The stack of schemas where the privileged function looks for a name, and who got there first in it.
struct LookupFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var lookup = NameLookup(.function, .trapFirst, .none)

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("The name to find", "O nome procurado"), selection: $lookup.target, options: [(.function, lang.t("the function lower(text)", "a função lower(text)")), (.table, lang.t("the table documents", "a tabela documents"))])
                FigurePicker(label: lang.t("The caller's search_path", "search_path de quem chama"), selection: $lookup.caller, options: NameLookup.Caller.allCases.map {
                    ($0, lang.t("caller: ", "quem chama: ") + $0.path.joined(separator: ", "))
                })
                FigurePicker(label: lang.t("The function's SET clause", "A cláusula SET da função"), selection: $lookup.clause, options: NameLookup.Clause.allCases.map {
                    ($0, $0.path.map { "SET search_path = " + ($0.isEmpty ? "''" : $0.joined(separator: ", ")) } ?? lang.t("function without SET", "função sem SET"))
                })
            }
            FigureSteps(notes: [start] + (0...last).map(note), pace: .milliseconds(2400)) { step in LookupStack(lookup: lookup, reached: step - 1) }
                .id(lookup)
        }
    }

    private var last: Int { lookup.foundAt ?? lookup.order.count - 1 }

    private var start: String {
        lookup.clause == .none
            ? lang.t("The function runs as `c27_owner`, but looks names up in the **caller's** path. Schemas in italics came in by themselves.", "A função roda como `c27_owner`, mas procura os nomes no caminho **de quem chamou**. Os schemas em itálico entraram sozinhos.")
            : lang.t("With the `SET` clause, the caller's path doesn't count during the call. Schemas in italics came in by themselves.", "Com a cláusula `SET`, o caminho de quem chamou não vale durante a chamada. Os schemas em itálico entraram sozinhos.")
    }

    private func note(_ i: Int) -> String {
        let schema = lookup.order[i], thing = lookup.target == .function ? "lower(text)" : "documents"
        if lookup.skips(schema) { return lang.t("`pg_temp` has a planted `lower(text)`, but functions are **never** looked up in the temporary schema.", "O `pg_temp` tem uma `lower(text)` plantada, mas funções **nunca** são procuradas no schema temporário.") }
        if i == lookup.foundAt {
            return NameLookup.planted(schema)
                ? lang.t("Found `\(schema).\(thing)`, which the intruder created. It is used **with the privileges of** `c27_owner`.", "Achou `\(schema).\(thing)`, que o intruso criou. Ela é usada **com os privilégios de** `c27_owner`.")
                : lang.t("Found the legitimate one, `\(schema).\(thing)`. What comes after it in the path no longer matters.", "Achou a legítima, `\(schema).\(thing)`. O que vem depois no caminho já não importa.")
        }
        if lookup.foundAt == nil, i == last { return lang.t("It ends without finding: error `42P01`. Failing is better than using the wrong table. The body has to say `c27.documents`.", "Termina sem achar: erro `42P01`. Falhar é melhor que usar a tabela errada. O corpo precisa dizer `c27.documents`.") }
        return lang.t("`\(schema)` doesn't have `\(thing)`. The search goes down.", "`\(schema)` não tem `\(thing)`. A busca desce.")
    }
}

private struct LookupStack: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lookup: NameLookup
    let reached: Int

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "person.badge.key.fill").accessibilityHidden(true)
                Text(verbatim: lang.t("running as c27_owner: ", "rodando como c27_owner: ") + (lookup.target == .function ? "lower(title)" : "FROM documents"))
            }
            .font(.system(size: max(12 * k, 11), weight: .semibold)).foregroundStyle(TokenPalette.keyword).padding(.bottom, 3)
            ForEach(Array(lookup.order.enumerated()), id: \.element) { floor($0, $1) }
        }
        .frame(maxWidth: 430 * k)
        // The stack has two to four floors, and the card doesn't change height with them.
        .frame(height: 4 * 41 * k + 26 * k, alignment: .top)
    }

    private func floor(_ i: Int, _ schema: String) -> some View {
        let found = i == lookup.foundAt && i <= reached, planted = NameLookup.planted(schema), here = i == reached
        let tint = found ? (planted ? Theme.fail : Theme.pass) : here ? Theme.warn : Theme.secondary
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return HStack(spacing: 8) {
            Text(verbatim: schema).italic(!lookup.written.contains(schema)).fontWeight(.semibold)
            Spacer(minLength: 4)
            if lookup.holds(schema) {
                Text(verbatim: (lookup.target == .function ? "lower(text)" : "documents") + (planted ? lang.t(", planted", ", plantada") : ""))
                    .foregroundStyle(planted ? Theme.fail : Theme.text).strikethrough(lookup.skips(schema) && i <= reached)
            }
        }
        .font(.system(size: max(12 * k, 11), design: .monospaced)).lineLimit(1).minimumScaleFactor(0.9)
        .padding(.horizontal, 10)
        .frame(height: 36 * k)
        .background(tint.opacity(found ? 0.22 : here ? 0.12 : 0.05), in: shape)
        .overlay(shape.strokeBorder(found || here ? tint : Theme.hairline, lineWidth: found ? 2 : 1))
        .opacity(reached >= 0 && i > reached ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }
}
