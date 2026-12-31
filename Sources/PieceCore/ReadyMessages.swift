import Foundation
import LearnCore

/// The messages of the database and HTTP ready-made functions, in Portuguese. Their code throws in
/// English because it's also the solution the learner reads; here only what the test panel shows
/// changes. An error as JavaScript writes it (`RangeError: getVarint: …`), in the app's language:
/// the message comes from JavaScriptCore or from a ready-made function, and both speak English. The
/// error name stays.
public enum EngineErrors {
    public static func text(_ error: String, in language: AppLanguage) -> String {
        guard language == .pt else { return error }
        guard let name = error.prefixMatch(of: /\w*Error:\s/)?.output else { return words(error, language) }
        return name + words(String(error.dropFirst(name.count)), language)
    }

    private static func words(_ message: String, _ language: AppLanguage) -> String {
        ReadyMessages.text(JavaScriptErrors.engine(message, language: language), in: language)
    }
}

enum ReadyMessages {
    static func text(_ message: String, in language: AppLanguage) -> String {
        guard language == .pt else { return message }
        for (pattern, portuguese) in portuguese {
            let translated = message.replacingOccurrences(of: "^\(pattern)$", with: portuguese, options: .regularExpression)
            if translated != message { return translated }
        }
        return message
    }

    private static let portuguese: [(String, String)] = [
        // database/js/kernel.ts: the disk and the WAL.
        (#"Disk\.read\((.+)\): the file has (.+) pages"#, "Disk.read($1): o arquivo tem $2 páginas"),
        (#"Disk\.write\((.+)\): the file has (.+) pages; it grows one page at a time"#, "Disk.write($1): o arquivo tem $2 páginas, e ele cresce uma página de cada vez"),
        (#"Disk\.write\((.+)\): a page has (.+) bytes, not (.+)"#, "Disk.write($1): uma página tem $2 bytes, e não $3"),
        (#"WalFile\.write\((.+)\): the file has (.+) bytes"#, "WalFile.write($1): o arquivo tem $2 bytes"),
        // database/js/pieces.ts: records, pages and trees.
        (#"putVarint: (.+) is not an integer from 0 to 2\^53 - 1"#, "putVarint: $1 não é um inteiro de 0 a 2^53 - 1"),
        (#"getVarint: the varint at (.+) runs past the end"#, "getVarint: o varint da posição $1 passa do fim"),
        (#"getVarint: the varint at (.+) is larger than 2\^53 - 1"#, "getVarint: o varint da posição $1 é maior que 2^53 - 1"),
        (#"getVarint: the varint at (.+) has 9 bytes, more than 2\^53 - 1 needs"#, "getVarint: o varint da posição $1 tem 9 bytes, mais do que 2^53 - 1 precisa"),
        (#"decodeRecord: integer beyond 2\^53"#, "decodeRecord: inteiro além de 2^53"),
        (#"decodeRecord: value (.+) runs past the end"#, "decodeRecord: o valor $1 passa do fim"),
        (#"decodeRecord: serial type (.+) is not supported"#, "decodeRecord: o serial type $1 não é aceito"),
        (#"(cell|insertCell|removeCell)\((.+)\): page (.+) has (.+) cells"#, "$1($2): a página $3 tem $4 células"),
        (#"page (.+) is not a b-tree page \(kind (.+)\)"#, "a página $1 não é de uma b-tree (tipo $2)"),
        (#"rewrite: the cells do not fit in page (.+)"#, "rewrite: as células não cabem na página $1"),
        (#"page\((.+)\): the database has (.+) pages"#, "page($1): o banco tem $2 páginas"),
        (#"free\((.+)\): not a page that can be freed"#, "free($1): esta página não pode ser liberada"),
        (#"insertRow: row too large for one page"#, "insertRow: a linha não cabe numa página"),
        (#"indexInsert: key too large for an index page"#, "indexInsert: a chave não cabe numa página de índice"),
        (#"UNIQUE constraint failed: rowid (.+)"#, "já existe uma linha com o rowid $1 (UNIQUE constraint failed)"),
        // database/js/query.ts, closer.ts and alter.ts: the catalog and SQL.
        (#"evaluate: an aggregate is computed by GroupBy"#, "evaluate: quem calcula uma agregação é o GroupBy"),
        (#"error in index (.+) after drop column: no such column: (.+)"#, "o índice $1 usa a coluna $2, e a coluna não pode sair enquanto ele existir"),
        (#"no such table: (.+)"#, "a tabela $1 não existe"),
        (#"no such column: (.+)"#, "a coluna $1 não existe"),
        (#"table (.+) already exists"#, "a tabela $1 já existe"),
        (#"index (.+) already exists"#, "o índice $1 já existe"),
        (#"(.+) is the rowid: the table is already ordered by it"#, "$1 é o rowid: a tabela já está ordenada por ele"),
        (#"cannot store (.+) value in (.+) column (.+)"#, "não dá para guardar um valor $1 na coluna $2 $3"),
        (#"datatype mismatch"#, "tipo de dado incompatível"),
        (#"malformed CREATE TABLE: (.+)"#, "CREATE TABLE malformado: $1"),
        (#"there is already another table or index with this name: (.+)"#, "já existe outra tabela ou índice com o nome $1"),
        (#"duplicate column name: (.+)"#, "coluna repetida: $1"),
        (#"near (.+): syntax error"#, "erro de sintaxe perto de $1"),
        (#"Cannot add a PRIMARY KEY column"#, "não dá para acrescentar uma coluna PRIMARY KEY"),
        (#"type mismatch on DEFAULT"#, "o DEFAULT não é do tipo da coluna"),
        (#"cannot drop PRIMARY KEY column: (.+)"#, "não dá para remover a coluna PRIMARY KEY $1"),
        (#"cannot drop column (.+): no other columns exist"#, "não dá para remover a coluna $1: ela é a única da tabela"),
        // tcp/js/http.ts.
        (#"request line needs three parts: (.+)"#, "a linha de requisição precisa de três partes: $1"),
        (#"invalid method: (.+)"#, "método inválido: $1"),
        (#"empty request target"#, "o alvo da requisição está vazio"),
        (#"unsupported version: (.+)"#, "versão não aceita: $1"),
        (#"header without a colon: (.+)"#, "cabeçalho sem dois-pontos: $1"),
        (#"invalid field name: (.+)"#, "nome de campo inválido: $1"),
        (#"data after the end of the request"#, "há dados depois do fim da requisição"),
        (#"body longer than Content-Length"#, "o corpo é maior que o Content-Length"),
        (#"invalid Content-Length: (.+)"#, "Content-Length inválido: $1"),
        (#"missing Host"#, "falta o Host"),
        (#"Transfer-Encoding is not supported"#, "o servidor não aceita Transfer-Encoding"),
        (#"cannot write the (.+) now: the writer is at (.+)"#, "não dá para escrever $1 agora: o escritor está em $2"),
        (#"chunked body already ended"#, "o corpo em chunks já terminou"),
    ]
}
