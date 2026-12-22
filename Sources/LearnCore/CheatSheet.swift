import Foundation

/// A folha de cola do fim de um capítulo, num bloco ```` ```cola ````:
///
/// ```text
/// cut -d, -f2     o campo 2, com vírgula separando
/// NF  NR          nº de campos, nº da linha
/// i\  a\  c\      insere antes, anexa depois, troca a linha
///                 (no macOS, o texto vai na linha de baixo)
/// ```
///
/// Dois ou mais espaços separam as partes de uma linha: a última é a explicação, e as de antes são
/// comandos. Uma linha de uma parte só é um comando sem explicação. Uma linha recuada continua a
/// explicação da de cima.
public struct CheatSheet: Sendable, Hashable {
    public let rows: [Row]

    public struct Row: Sendable, Hashable {
        /// Um comando, ou os que a linha explica juntos.
        public let commands: [String]
        public let explanation: String?
    }

    public init(_ text: String, language: AppLanguage = .en) throws(DrawingParseError) {
        var rows: [Row] = []
        for (i, line) in text.components(separatedBy: "\n").enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            if line.first?.isWhitespace == true {
                guard let last = rows.last, let explanation = last.explanation else {
                    throw DrawingParseError(line: i + 1, message: language.t("no explanation above to continue", "não há explicação acima para continuar"), language: language)
                }
                rows[rows.count - 1] = Row(commands: last.commands, explanation: explanation + " " + trimmed)
                continue
            }
            let parts = trimmed.split(separator: /\s{2,}/).map(String.init)
            rows.append(parts.count == 1 ? Row(commands: parts, explanation: nil)
                                         : Row(commands: parts.dropLast(), explanation: parts.last))
        }
        guard !rows.isEmpty else {
            throw DrawingParseError(line: 0, message: language.t("empty cheat sheet", "cola vazia"), language: language)
        }
        self.rows = rows
    }
}
