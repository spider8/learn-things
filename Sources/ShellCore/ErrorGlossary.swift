import Foundation
import LearnCore

/// As mensagens do bash e das ferramentas do macOS que mais aparecem para quem começa,
/// explicadas em inglês e em português. A explicação é escolhida pelo texto da mensagem, que
/// sai sempre em inglês (o app roda tudo com `LANG=en_US.UTF-8`).
public enum ErrorGlossary {
    public struct Entry: Sendable, Hashable, Identifiable {
        /// Um nome curto e estável, usado nos testes.
        public let id: String
        public let title: String
        /// Markdown curto: o que aconteceu e o conserto mais comum.
        public let text: String
        /// Trechos que identificam a mensagem; basta um aparecer.
        let patterns: [String]
    }

    /// A primeira explicação cujo trecho aparece na mensagem.
    public static func match(_ message: String, in language: AppLanguage) -> Entry? {
        table(language).first { entry in entry.patterns.contains { message.contains($0) } }
    }

    /// As explicações das linhas de uma saída de erro, sem repetir.
    public static func matches(in stderr: String, language: AppLanguage) -> [Entry] {
        var seen: Set<String> = []
        return stderr.components(separatedBy: "\n").compactMap { match($0, in: language) }.filter { seen.insert($0.id).inserted }
    }

    public static func entry(id: String, in language: AppLanguage) -> Entry? {
        table(language).first { $0.id == id }
    }

    public static func all(in language: AppLanguage) -> [Entry] { table(language) }

    static func table(_ language: AppLanguage) -> [Entry] { language == .pt ? portuguese : english }

    /// Em ordem: as mensagens mais específicas antes das mais gerais. Os ids e os trechos são os
    /// mesmos nos dois idiomas.
    static let portuguese: [Entry] = [
        Entry(id: "crlf", title: "Fim de linha do Windows",
              text: "O `$'\\r'` é um retorno de carro escondido no fim das linhas: o arquivo foi salvo com fim de linha do Windows (CRLF), e o bash lê o `\\r` como parte do comando. Converta com `tr -d '\\r' < velho.sh > novo.sh`.",
              patterns: ["$'\\r'"]),
        Entry(id: "bash4", title: "Recurso do bash 4 ou mais novo",
              text: "O bash do macOS é o 3.2, de 2007. `declare -A` (arrays associativos), `mapfile`/`readarray` e `${var^^}`/`${var,,}` (maiúsculas e minúsculas) só existem do bash 4 em diante. Aqui, use `tr '[:lower:]' '[:upper:]'`, um laço `while read` ou o `awk`.",
              patterns: ["-A: invalid option", "mapfile: command not found", "readarray: command not found", "^^}: bad substitution", ",,}: bad substitution", "^}: bad substitution"]),
        Entry(id: "nao-encontrado", title: "Comando não encontrado",
              text: "O bash não achou um programa com esse nome no `PATH`. Confira a grafia. Se o nome é o de uma variável, faltou o `$`. E se a linha é `x = 1`, os espaços em volta do `=` fizeram o bash rodar um comando chamado `x`: atribuição é `x=1`, colado.",
              patterns: ["command not found"]),
        Entry(id: "token-inesperado", title: "Erro de sintaxe perto de um token",
              text: "O bash achou uma palavra-chave onde não esperava. O mais comum: falta o `then` depois do `if` (ou o `do` depois do `for`/`while`), ou falta o `;` antes dele quando estão na mesma linha: `if [ \"$x\" = a ]; then`. Um `fi`, `done` ou `esac` sem o par de abertura dá o mesmo erro.",
              patterns: ["syntax error near unexpected token"]),
        Entry(id: "fim-inesperado", title: "O arquivo acabou antes da hora",
              text: "Algo foi aberto e não foi fechado: um `if` sem `fi`, um `for` ou `while` sem `done`, um `case` sem `esac`, uma `{` sem `}`, uma aspa sem par ou um here-document sem a linha do delimitador. A linha do erro é a última do arquivo; o problema está antes.",
              patterns: ["unexpected end of file", "unexpected EOF while looking for matching"]),
        Entry(id: "nao-definida", title: "Variável não definida",
              text: "Com `set -u`, ler uma variável que nunca recebeu valor é erro, e o script para. Dê um valor antes, ou use um padrão: `${nome:-}` (vazio) ou `${1:-padrao}`.",
              patterns: ["unbound variable"]),
        Entry(id: "substituicao", title: "Substituição inválida",
              text: "O bash não entendeu o que está dentro de `${...}`. Confira as chaves e o nome: `${nome}`, `${#nome}`, `${nome%.txt}`. Espaços ali dentro não valem.",
              patterns: ["bad substitution"]),
        Entry(id: "inteiro-esperado", title: "Número esperado",
              text: "`-eq`, `-lt`, `-gt` e companhia comparam números inteiros, e um dos lados não é um. Confira o valor (um `echo` antes ajuda), e use `=` ou `!=` para comparar texto.",
              patterns: ["integer expression expected"]),
        Entry(id: "muitos-argumentos", title: "Argumentos demais no teste",
              text: "Quase sempre é uma variável sem aspas dentro de `[ ]`: com espaços no valor, ela vira várias palavras. Escreva `[ \"$nome\" = x ]`, com aspas, ou use `[[ ]]`.",
              patterns: ["too many arguments"]),
        Entry(id: "operador-unario", title: "Faltou um lado da comparação",
              text: "Uma variável vazia e sem aspas some de dentro do `[ ]`: `[ $x = a ]` vira `[ = a ]`. Com aspas, ela continua lá, vazia: `[ \"$x\" = a ]`.",
              patterns: ["unary operator expected", "binary operator expected"]),
        Entry(id: "colchete", title: "Faltou o `]`",
              text: "O `[` é um comando, e o `]` é o último argumento dele: os dois precisam de espaço em volta. `[\"$a\"=b]` não funciona; `[ \"$a\" = b ]` funciona.",
              patterns: ["missing `]'", "missing `]]'"]),
        Entry(id: "base", title: "Número com zero na frente",
              text: "Na aritmética do bash, um número que começa com `0` é lido em base 8, e `08` e `09` não existem em base 8. Force a base 10 com `$((10#$n))`.",
              patterns: ["value too great for base"]),
        Entry(id: "divisao-zero", title: "Divisão por zero",
              text: "A aritmética do bash é de inteiros e não tem infinito: dividir (ou tirar o resto) por zero interrompe o comando. Teste o divisor antes.",
              patterns: ["division by 0"]),
        Entry(id: "operando", title: "Conta incompleta",
              text: "A expressão dentro de `$(( ))` está faltando um número, quase sempre porque uma variável estava vazia: `$(( $x + 1 ))` com `x` vazio vira `$((  + 1 ))`. Dentro de `$(( ))`, use o nome sem `$`: `$(( x + 1 ))` trata vazio como zero.",
              patterns: ["operand expected", "syntax error in expression"]),
        Entry(id: "redirecionamento", title: "Redirecionamento ambíguo",
              text: "O nome do arquivo depois de `>` ou `<` virou nada ou várias palavras: a variável está vazia ou tem espaços. Use aspas: `> \"$saida\"`.",
              patterns: ["ambiguous redirect"]),
        Entry(id: "somente-leitura", title: "Variável somente leitura",
              text: "A variável foi marcada com `readonly` (ou é uma do próprio bash, como `UID`), e não pode receber outro valor.",
              patterns: ["readonly variable"]),
        Entry(id: "identificador", title: "Nome de variável inválido",
              text: "Nomes de variável têm letras, números e `_`, e não começam com número. `minha-var` e `1x` não valem; `minha_var` e `x1` valem. Também acontece com `$` onde não devia: `read $nome` em vez de `read nome`.",
              patterns: ["not a valid identifier"]),
        Entry(id: "indice", title: "Índice de array inválido",
              text: "O índice entre colchetes não é um número válido (ou é negativo, o que o bash 3.2 não aceita). Para o último elemento, use `${arr[${#arr[@]}-1]}`.",
              patterns: ["bad array subscript"]),
        Entry(id: "opcao-invalida", title: "Opção que esta versão não tem",
              text: "As ferramentas do macOS são as versões BSD, e algumas opções do GNU (do Linux) não existem nelas: `grep -P`, `sed -i` sem argumento, `date -d`, `readlink -f` em versões antigas. A mensagem de uso logo abaixo lista o que existe aqui.",
              patterns: ["invalid option", "illegal option", "unrecognized option"]),
        Entry(id: "sed-s", title: "Comando s do sed incompleto",
              text: "O `s` do sed tem três separadores: `s/velho/novo/`. Faltou o último, ou o texto contém o separador. Troque o separador por outro caractere: `s|/usr|/opt|`.",
              patterns: ["unterminated substitute", "unescaped newline inside substitute pattern", "unterminated s command"]),
        Entry(id: "awk-sintaxe", title: "Erro de sintaxe no awk",
              text: "O programa do awk vai entre aspas simples, e as chaves precisam fechar: `awk '{ print $1 }'`. Com aspas duplas, o shell troca `$1` antes de o awk ver.",
              patterns: ["awk: syntax error", "awk: illegal statement", "awk: non-terminated"]),
        Entry(id: "sem-arquivo", title: "Arquivo ou pasta não existe",
              text: "O caminho não existe a partir da pasta atual. Confira a grafia (maiúsculas contam) e se o nome tem espaços: sem aspas, `meu arquivo.txt` vira dois nomes.",
              patterns: ["No such file or directory"]),
        Entry(id: "permissao", title: "Permissão negada",
              text: "Para rodar um script como `./script.sh`, ele precisa do bit de execução: `chmod +x script.sh`. Ou rode com `bash script.sh`. Também aparece ao tentar escrever num arquivo protegido.",
              patterns: ["Permission denied"]),
        Entry(id: "e-pasta", title: "É uma pasta",
              text: "O comando esperava um arquivo e recebeu uma pasta. Para percorrer o que tem dentro, use `find` ou um glob como `pasta/*`.",
              patterns: ["Is a directory"]),
    ]

    static let english: [Entry] = [
        Entry(id: "crlf", title: "Windows line endings",
              text: "The `$'\\r'` is a hidden carriage return at the end of each line: the file was saved with Windows line endings (CRLF), and bash reads the `\\r` as part of the command. Convert it with `tr -d '\\r' < old.sh > new.sh`.",
              patterns: ["$'\\r'"]),
        Entry(id: "bash4", title: "A bash 4 (or newer) feature",
              text: "The bash on macOS is 3.2, from 2007. `declare -A` (associative arrays), `mapfile`/`readarray` and `${var^^}`/`${var,,}` (upper and lower case) only exist from bash 4 on. Here, use `tr '[:lower:]' '[:upper:]'`, a `while read` loop, or `awk`.",
              patterns: ["-A: invalid option", "mapfile: command not found", "readarray: command not found", "^^}: bad substitution", ",,}: bad substitution", "^}: bad substitution"]),
        Entry(id: "nao-encontrado", title: "Command not found",
              text: "Bash found no program with that name in `PATH`. Check the spelling. If the name is a variable's, the `$` is missing. And if the line is `x = 1`, the spaces around `=` made bash run a command called `x`: assignment is `x=1`, with no spaces.",
              patterns: ["command not found"]),
        Entry(id: "token-inesperado", title: "Syntax error near a token",
              text: "Bash found a keyword where it didn't expect one. Most often the `then` after `if` (or the `do` after `for`/`while`) is missing, or the `;` before it when both are on one line: `if [ \"$x\" = a ]; then`. A `fi`, `done` or `esac` without its opening partner gives the same error.",
              patterns: ["syntax error near unexpected token"]),
        Entry(id: "fim-inesperado", title: "The file ended too soon",
              text: "Something was opened and never closed: an `if` without `fi`, a `for` or `while` without `done`, a `case` without `esac`, a `{` without `}`, an unpaired quote, or a here-document without its delimiter line. The error points at the last line; the problem is earlier.",
              patterns: ["unexpected end of file", "unexpected EOF while looking for matching"]),
        Entry(id: "nao-definida", title: "Unbound variable",
              text: "With `set -u`, reading a variable that was never given a value is an error, and the script stops. Give it a value first, or use a default: `${name:-}` (empty) or `${1:-default}`.",
              patterns: ["unbound variable"]),
        Entry(id: "substituicao", title: "Bad substitution",
              text: "Bash didn't understand what's inside `${...}`. Check the braces and the name: `${name}`, `${#name}`, `${name%.txt}`. No spaces in there.",
              patterns: ["bad substitution"]),
        Entry(id: "inteiro-esperado", title: "A number was expected",
              text: "`-eq`, `-lt`, `-gt` and friends compare integers, and one side isn't one. Check the value (an `echo` first helps), and use `=` or `!=` to compare text.",
              patterns: ["integer expression expected"]),
        Entry(id: "muitos-argumentos", title: "Too many arguments to the test",
              text: "It's almost always an unquoted variable inside `[ ]`: with spaces in its value, it turns into several words. Write `[ \"$name\" = x ]`, with quotes, or use `[[ ]]`.",
              patterns: ["too many arguments"]),
        Entry(id: "operador-unario", title: "One side of the comparison is missing",
              text: "An empty, unquoted variable vanishes from inside `[ ]`: `[ $x = a ]` becomes `[ = a ]`. With quotes it stays there, empty: `[ \"$x\" = a ]`.",
              patterns: ["unary operator expected", "binary operator expected"]),
        Entry(id: "colchete", title: "The `]` is missing",
              text: "`[` is a command, and `]` is its last argument: both need spaces around them. `[\"$a\"=b]` doesn't work; `[ \"$a\" = b ]` does.",
              patterns: ["missing `]'", "missing `]]'"]),
        Entry(id: "base", title: "A number with a leading zero",
              text: "In bash arithmetic, a number starting with `0` is read in base 8, and `08` and `09` don't exist in base 8. Force base 10 with `$((10#$n))`.",
              patterns: ["value too great for base"]),
        Entry(id: "divisao-zero", title: "Division by zero",
              text: "Bash arithmetic is integer-only and has no infinity: dividing (or taking the remainder) by zero stops the command. Check the divisor first.",
              patterns: ["division by 0"]),
        Entry(id: "operando", title: "Incomplete arithmetic",
              text: "The expression inside `$(( ))` is missing a number, usually because a variable was empty: `$(( $x + 1 ))` with an empty `x` becomes `$((  + 1 ))`. Inside `$(( ))`, use the bare name: `$(( x + 1 ))` treats empty as zero.",
              patterns: ["operand expected", "syntax error in expression"]),
        Entry(id: "redirecionamento", title: "Ambiguous redirect",
              text: "The file name after `>` or `<` turned into nothing, or into several words: the variable is empty or has spaces. Quote it: `> \"$out\"`.",
              patterns: ["ambiguous redirect"]),
        Entry(id: "somente-leitura", title: "Read-only variable",
              text: "The variable was marked `readonly` (or it's one of bash's own, like `UID`), and can't take another value.",
              patterns: ["readonly variable"]),
        Entry(id: "identificador", title: "Not a valid variable name",
              text: "Variable names have letters, digits and `_`, and don't start with a digit. `my-var` and `1x` aren't valid; `my_var` and `x1` are. It also happens with a `$` where there shouldn't be one: `read $name` instead of `read name`.",
              patterns: ["not a valid identifier"]),
        Entry(id: "indice", title: "Bad array subscript",
              text: "The index in brackets isn't a valid number (or it's negative, which bash 3.2 doesn't accept). For the last element, use `${arr[${#arr[@]}-1]}`.",
              patterns: ["bad array subscript"]),
        Entry(id: "opcao-invalida", title: "An option this version doesn't have",
              text: "The tools on macOS are the BSD versions, and some GNU (Linux) options don't exist in them: `grep -P`, `sed -i` without an argument, `date -d`, `readlink -f` on older versions. The usage message just below lists what exists here.",
              patterns: ["invalid option", "illegal option", "unrecognized option"]),
        Entry(id: "sed-s", title: "Incomplete sed s command",
              text: "sed's `s` takes three separators: `s/old/new/`. The last one is missing, or the text contains the separator. Switch to another character: `s|/usr|/opt|`.",
              patterns: ["unterminated substitute", "unescaped newline inside substitute pattern", "unterminated s command"]),
        Entry(id: "awk-sintaxe", title: "awk syntax error",
              text: "The awk program goes in single quotes, and the braces must close: `awk '{ print $1 }'`. With double quotes, the shell replaces `$1` before awk sees it.",
              patterns: ["awk: syntax error", "awk: illegal statement", "awk: non-terminated"]),
        Entry(id: "sem-arquivo", title: "No such file or directory",
              text: "The path doesn't exist from the current folder. Check the spelling (case matters) and whether the name has spaces: without quotes, `my file.txt` turns into two names.",
              patterns: ["No such file or directory"]),
        Entry(id: "permissao", title: "Permission denied",
              text: "To run a script as `./script.sh`, it needs the execute bit: `chmod +x script.sh`. Or run it with `bash script.sh`. It also shows up when writing to a protected file.",
              patterns: ["Permission denied"]),
        Entry(id: "e-pasta", title: "Is a directory",
              text: "The command expected a file and got a folder. To go through what's inside, use `find` or a glob like `folder/*`.",
              patterns: ["Is a directory"]),
    ]
}
