import LearnCore

/// Os comandos que o editor do curso entende, na ordem em que o painel de comandos os mostra.
public enum EditorCommands {
    public struct Group: Sendable, Identifiable {
        public let title: String
        public let commands: [Command]
        public var id: String { title }
    }

    public struct Command: Sendable, Hashable, Identifiable {
        /// Separadas por espaço, na notação do curso; `{c}` é um caractere qualquer, e `{mov}`, um movimento.
        public let keys: String
        public let does: String
        public var id: String { keys }
    }

    public static func groups(_ lang: AppLanguage) -> [Group] {
        func command(_ keys: String, _ en: String, _ pt: String) -> Command { Command(keys: keys, does: lang.t(en, pt)) }
        let mov = lang.t("{mot}", "{mov}")
        return [
            Group(title: lang.t("Moving", "Andar"), commands: [
                command("h j k l", "left, down, up, right", "esquerda, baixo, cima, direita"),
                command("0 ^ $", "start of the line, first non-blank, end", "começo da linha, primeiro não branco, fim"),
                command("w b e ge", "by words", "por palavras"),
                command("W B E gE", "by words separated by blanks", "por palavras separadas por brancos"),
                command("gg G", "first line, last line", "primeira linha, última linha"),
                command("f{c} t{c} F{c} T{c}", "to a character on the line, or just before it", "até um caractere da linha, ou logo antes dele"),
                command("; ,", "repeat the last f or t, forward or back", "repetir o último f ou t, no mesmo sentido ou no outro"),
                command("%", "the matching bracket", "o par do parêntese, colchete ou chave"),
            ]),
            Group(title: lang.t("Typing", "Digitar"), commands: [
                command("i a", "before the cursor, after it", "antes do cursor, depois dele"),
                command("I A", "at the start of the line, at the end", "no começo da linha, no fim"),
                command("o O", "on a new line below, above", "numa linha nova embaixo, em cima"),
                command("<Esc>", "back to Normal mode", "voltar ao modo Normal"),
            ]),
            Group(title: lang.t("Changing", "Mudar"), commands: [
                command("d\(mov) c\(mov) y\(mov)", "delete, change or copy up to where a motion goes", "apagar, trocar ou copiar até onde um movimento vai"),
                command("dd cc yy", "the whole line", "a linha inteira"),
                command("x X s", "the character under the cursor, the one before, change it", "o caractere do cursor, o anterior, trocar o do cursor"),
                command("D C", "to the end of the line", "até o fim da linha"),
                command("S Y", "change the line, copy it", "trocar a linha, copiá-la"),
                command("p P", "put what was deleted or copied, after or before", "pôr o que foi apagado ou copiado, depois ou antes"),
            ]),
            Group(title: lang.t("Text objects, after d, c or y", "Objetos de texto, depois de d, c ou y"), commands: [
                command("iw aw iW aW", "the word; with a, the blank beside it too", "a palavra; com a, também o branco ao lado"),
                command("i\" a\" i' a' i` a`", "what is between quotes; with a, the quotes too", "o que está entre aspas; com a, as aspas também"),
                command("i( a( i[ a[ i{ a{ i< a<", "what is between brackets", "o que está entre parênteses, colchetes, chaves ou < >"),
                command("ip ap", "the paragraph", "o parágrafo"),
            ]),
            Group(title: lang.t("Undoing, repeating and saving", "Desfazer, repetir e gravar"), commands: [
                command("u <C-r>", "undo, redo (Control-R)", "desfazer, refazer (Control-R)"),
                command(".", "repeat the last change", "repetir a última mudança"),
                command(":w", "keep the text in the course", "guardar o texto no curso"),
            ]),
        ]
    }
}
