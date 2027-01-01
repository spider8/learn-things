import LearnCore
import LearnUI
import SwiftUI

/// Help ▸ vim mode commands: what the engine (`VimEngine`) understands and what it doesn't have.
struct VimHelpSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    let language: AppLanguage
    let scale: CGFloat
    let window: CGSize

    private var width: CGFloat { min(760, window.width - 80) }

    private struct Row {
        let keys: String, meaning: String
    }

    private struct Group {
        let title: String, rows: [Row]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(language.t("Vim Mode", "Modo vim")).font(Theme.panelTitle(scale)).accessibilityAddTraits(.isHeader)
                Spacer()
                Toggle(language.t("Use in code editors", "Usar nos editores de código"), isOn: $vimMode)
                    .toggleStyle(.namedSwitch)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if width < 700 * min(scale, 1.4) {
                        column([motions, search, changes, objects, history])
                    } else {
                        HStack(alignment: .top, spacing: 28) {
                            column([motions, search])
                            column([changes, objects, history])
                        }
                    }
                    Text(language.t(
                        "y also copies to the Mac clipboard; d, c and x do not, so they never replace what you copied elsewhere. To paste from another app, use \"+p or ⌘V. There are no macros, marks, named registers, visual block, Replace mode (R), :s, = or gq; gu and gU work on a selection.",
                        "O y também copia para a área de transferência do Mac; d, c e x, não, e assim nunca trocam o que você copiou em outro lugar. Para colar de outro app, use \"+p ou ⌘V. Não há macros, marcas, registros com nome, visual em bloco, modo Substituir (R), :s, = nem gq; gu e gU valem numa seleção."
                    ))
                    .font(Theme.scaled(12.5, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    Text(language.t(
                        "The numbers beside the code count from the cursor line, for commands such as 5j. A line with an error keeps its real number. To see the real number on every line, turn off Edit ▸ Relative Line Numbers.",
                        "Os números ao lado do código contam a partir da linha do cursor, para comandos como 5j. Uma linha com erro mantém o número real. Para ver o número real em todas as linhas, desligue Editar ▸ Numeração relativa."
                    ))
                    .font(Theme.scaled(12.5, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.trailing, 8)
            }
            HStack {
                Spacer()
                Button(language.t("Close", "Fechar")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    // Return closes through the button; Esc, through here.
                    .background { Button("") { dismiss() }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true) }
            }
        }
        .padding(20)
        .frame(width: width, height: min(600, window.height - 60))
    }

    private func column(_ groups: [Group]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.title).font(Theme.cardTitle(scale)).accessibilityAddTraits(.isHeader)
                    // A `Grid` here measures the height with another width, and the column runs
                    // over the text below.
                    ForEach(group.rows, id: \.keys) { row in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(row.keys)
                                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                                .foregroundStyle(Theme.text)
                                .frame(width: 104 * scale, alignment: .leading)
                            Text(row.meaning)
                                .font(Theme.scaled(12.5, scale: scale))
                                .foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var motions: Group {
        Group(title: language.t("Move", "Andar"), rows: [
            Row(keys: "h j k l", meaning: language.t("left, down, up, right", "esquerda, baixo, cima, direita")),
            Row(keys: "w b e ge", meaning: language.t("by word; W B E count only spaces", "por palavra; W B E só contam os espaços")),
            Row(keys: "0 ^ $", meaning: language.t("start, first character and end of the line", "começo, primeiro caractere e fim da linha")),
            Row(keys: "12|", meaning: language.t("column 12 of the line", "coluna 12 da linha")),
            Row(keys: "f t F T ; ,", meaning: language.t("to a character in the line, and again", "até um caractere da linha, e de novo")),
            Row(keys: "gg G 12G :12", meaning: language.t("first line, last line, line 12", "primeira linha, última, linha 12")),
            Row(keys: "{ } %", meaning: language.t("paragraph; matching bracket", "parágrafo; o par do parêntese")),
            Row(keys: "+ - _", meaning: language.t("first character of the next, previous or current line", "primeiro caractere da linha seguinte, da anterior ou desta")),
            Row(keys: "⌃d ⌃u ⌃f ⌃b", meaning: language.t("half a page, a whole page", "meia página, uma página")),
        ])
    }

    private var search: Group {
        Group(title: language.t("Search", "Buscar"), rows: [
            Row(keys: "/ ? n N", meaning: language.t("forward, backward, next, previous", "adiante, para trás, próxima, anterior")),
            Row(keys: "* #", meaning: language.t("the word under the cursor", "a palavra do cursor")),
        ])
    }

    private var changes: Group {
        Group(title: language.t("Change", "Mudar"), rows: [
            Row(keys: "i a I A o O", meaning: language.t("type; Esc goes back to Normal", "digitar; Esc volta ao Normal")),
            Row(keys: "d c y > <", meaning: language.t("delete, change, copy, indent: with a motion, as in d2w, or twice for the line, as in dd", "apagar, trocar, copiar, recuar: com um movimento, como d2w, ou duas vezes para a linha, como dd")),
            Row(keys: "x X s D C S Y", meaning: language.t("shortcuts for the same operators", "atalhos dos mesmos operadores")),
            Row(keys: "p P", meaning: language.t("paste after or before", "colar depois ou antes")),
            Row(keys: "r ~ J gJ", meaning: language.t("replace, switch case, join lines", "substituir, trocar a caixa, juntar linhas")),
            Row(keys: "v V", meaning: language.t("select characters or lines", "selecionar caracteres ou linhas")),
        ])
    }

    private var objects: Group {
        Group(title: language.t("Text objects, after d, c, y or v", "Objetos de texto, depois de d, c, y ou v"), rows: [
            Row(keys: "iw aw iW aW", meaning: language.t("word, without or with its space", "palavra, sem ou com o espaço dela")),
            Row(keys: "i( i[ i{ i<", meaning: language.t("inside the brackets; a( takes them too", "dentro do par; a( leva o par também")),
            Row(keys: "i\" i' i`", meaning: language.t("inside the quotes", "dentro das aspas")),
            Row(keys: "ip ap", meaning: language.t("paragraph", "parágrafo")),
        ])
    }

    private var history: Group {
        Group(title: language.t("Undo and repeat", "Desfazer e repetir"), rows: [
            Row(keys: "u ⌃r", meaning: language.t("undo, redo", "desfazer, refazer")),
            Row(keys: ".", meaning: language.t("repeat the last change", "repetir a última mudança")),
        ])
    }
}
