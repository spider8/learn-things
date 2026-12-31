import LearnCore

/// The mistakes of the tokenizer module. The code is the same in both languages, so each one runs in both.
let tokenizerWrongAnswers: [WrongAnswer] = ([
    // tok-posicoes
    both("tok-posicoes", "the value is the text, not the number", "o valor é o texto, não o número", "value: Number(text)", "value: text"),
    both("tok-posicoes", "the end is the last character", "o fim é o último caractere", "value: Number(text), start, end: s.pos", "value: Number(text), start, end: s.pos - 1"),
    both("tok-posicoes", "the end comes from the value's length", "o fim sai do tamanho do valor", "value: Number(text), start, end: s.pos", "value: Number(text), start, end: start + String(Number(text)).length"),
    both("tok-posicoes", "accepts a dot with nothing after it", "aceita ponto sem nada depois", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]+(\.[0-9]*)?"#),
    both("tok-posicoes", "accepts several dots", "aceita vários pontos", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]+(\.[0-9]+)*"#),
    both("tok-posicoes", "names without capitals", "nomes sem maiúsculas", "[A-Za-z_][A-Za-z0-9_]*", "[a-z_][A-Za-z0-9_]*"),
    both("tok-posicoes", "names can't start with _", "nomes não começam com _", "[A-Za-z_][A-Za-z0-9_]*", "[A-Za-z][A-Za-z0-9_]*"),
    both("tok-posicoes", "the - makes a range in the symbols", "o - vira uma faixa nos símbolos", #"[-+*\/=(){},;]"#, #"[+-=(){},;]"#),
    both("tok-posicoes", "the number takes the sign", "o número leva o sinal", #"/[0-9]+(\.[0-9]+)?/"#, #"/-?[0-9]+(\.[0-9]+)?/"#),
    both("tok-posicoes", "accepts any Unicode letter", "aceita qualquer letra do Unicode", "/[A-Za-z_][A-Za-z0-9_]*/", #"/[\p{L}_][\p{L}0-9_]*/u"#),

    // tok-operadores
    both("tok-operadores", "one-character operators come first", "os operadores de um caractere vêm antes", "for (const op of OPERATORS)", "for (const op of OPERATORS.toReversed())"),
    both("tok-operadores", "the keyword is matched before the name", "a palavra-chave é procurada antes do nome", "  if ((text = s.match(/[A-Za-z_]", "  if ((text = s.match(/let|if|else|while/))) return { type: 'kw', value: text, start, end: s.pos };\n  if ((text = s.match(/[A-Za-z_]"),
    both("tok-operadores", "keywords ignore case", "as palavras-chave ignoram maiúsculas", "KEYWORDS.has(text)", "KEYWORDS.has(text.toLowerCase())"),
    both("tok-operadores", "the table is a plain object", "a tabela é um objeto comum", "KEYWORDS.has(text)", "({ let: 1, if: 1, else: 1, while: 1 } as any)[text]"),
    both("tok-operadores", "accepts a lone &", "aceita um & sozinho", "  '<', '>',", "  '&', '<', '>',"),
    both("tok-operadores", "accepts a lone |", "aceita um | sozinho", "  '<', '>',", "  '|', '<', '>',"),
    both("tok-operadores", "forgets !=", "esquece o !=", "'!=', ", ""),
    both("tok-operadores", "=== is one token", "=== é um token só", "  '<=', '>=',", "  '===', '<=', '>=',"),
    both("tok-operadores", "keywords come out as names", "as palavras-chave saem como nomes", "? 'kw' : 'ident'", "? 'ident' : 'ident'"),

    // tok-trivia
    both("tok-trivia", "skips only one piece of trivia", "pula um pedaço só da trivia", "    s.pos = end + 2;", "    s.pos = end + 2;\n    return;"),
    both("tok-trivia", "the opening asterisk also closes", "o asterisco que abre também fecha", "indexOf('*/', s.pos)", "indexOf('*/', s.pos - 1)"),
    both("tok-trivia", "the error is at the end of the text", "o erro fica no fim do texto", "', start);\n    s.pos", "', s.src.length);\n    s.pos"),
    both("tok-trivia", "an unclosed comment runs to the end", "o comentário sem fim vai até o fim", "if (end < 0) s.error(", "if (end < 0) { s.pos = s.src.length; return; }\n    if (end < 0) s.error("),
    both("tok-trivia", "the line comment eats the line break and a line", "o comentário de linha leva a linha seguinte", #"/\/\/[^\n]*/"#, #"/\/\/[^\n]*\n?[^\n]*/"#),
    both("tok-trivia", "comments nest", "os comentários se encaixam", "const end = s.src.indexOf('*/', s.pos);", "let end = s.src.indexOf('*/', s.pos);\n    if (s.src.slice(s.pos, end).includes('/*')) end = s.src.indexOf('*/', end + 2);"),
    both("tok-trivia", "columns from 0", "colunas a partir de 0", "(pos - lineStarts[low] + 1)", "(pos - lineStarts[low])"),
    both("tok-trivia", "lines from 0", "linhas a partir de 0", "return (low + 1)", "return low"),
    both("tok-trivia", "the line starts at the line break", "a linha começa na quebra", "lineStarts.push(i + 1)", "lineStarts.push(i)"),
    both("tok-trivia", "CRLF counts twice", "CRLF conta duas vezes", #"if (src[i] === '\n')"#, #"if (src[i] === '\n' || src[i] === '\r')"#),
    both("tok-trivia", "a tab is worth four columns", "a tabulação vale quatro colunas", "(pos - lineStarts[low] + 1)", #"(s.src.slice(lineStarts[low], pos).replaceAll('\t', '    ').length + 1)"#),
    both("tok-trivia", "columns count whole characters", "a coluna conta caracteres inteiros", "(pos - lineStarts[low] + 1)", "([...s.src.slice(lineStarts[low], pos)].length + 1)"),

    // tok-strings
    both("tok-strings", "the escapes stay in the value", "os escapes ficam no valor", "return char;", #"return '\\' + char;"#),
    both("tok-strings", "the end comes from the value's length", "o fim sai do tamanho do valor", "return { type: 'str', value, start, end: s.pos };", "return { type: 'str', value, start, end: start + value.length + 2 };"),
    both("tok-strings", "the range leaves the quotes out", "a faixa deixa as aspas de fora", "return { type: 'str', value, start, end: s.pos };", "return { type: 'str', value, start: start + 1, end: s.pos - 1 };"),
    both("tok-strings", "a string crosses the line", "o texto atravessa a linha", #"s.eof() || s.check('\n')"#, "s.eof()"),
    both("tok-strings", "the unclosed string is reported where it stopped", "o texto sem fim é apontado onde parou", "', start);\n    value", "');\n    value"),
    both("tok-strings", "the bad escape is reported at the letter", "o escape errado é apontado na letra", "', start);\n  s.next();", "');\n  s.next();"),
    both("tok-strings", "an unknown escape is the letter itself", "o escape desconhecido é a própria letra", "ESCAPES.get(s.peek())", "(ESCAPES.get(s.peek()) ?? (s.peek() || undefined))"),
    both("tok-strings", "\\u takes any number of digits", "\\u leva quantos dígitos houver", "[0-9a-fA-F]{4}", "[0-9a-fA-F]+"),
    both("tok-strings", "\\u only in lowercase", "\\u só com minúsculas", "[0-9a-fA-F]{4}", "[0-9a-f]{4}"),
    both("tok-strings", "forgets \\t", "esquece o \\t", #"['t', '\t'], "#, ""),
    both("tok-strings", "accepts \\0", "aceita \\0", #"['t', '\t'], "#, #"['t', '\t'], ['0', '\0'], "#),

    // tok-erros
    both("tok-erros", "one error per character", "um erro por caractere", "(),;]+/);", "(),;]/);"),
    both("tok-erros", "the invalid stretch crosses whitespace", "o trecho inválido atravessa o espaço", #"[^ \t\r\n0-9"#, "[^0-9"),
    both("tok-erros", "the invalid stretch swallows a string", "o trecho inválido engole um texto", #"A-Za-z_"+\-*"#, #"A-Za-z_+\-*"#),
    both("tok-erros", "an unclosed string has no token", "o texto sem fim não tem token", #"if (!s.match('"')) errors.push(start);"#, #"if (!s.match('"')) { errors.push(start); return null; }"#),
    both("tok-erros", "an unclosed string goes to the end", "o texto sem fim vai até o fim", #"/[^"\n]*/"#, #"/[^"]*/"#),
    both("tok-erros", "an unclosed string isn't an error", "o texto sem fim não é erro", #"if (!s.match('"')) errors.push(start);"#, #"s.match('"');"#),
    both("tok-erros", "the error is after the stretch", "o erro fica depois do trecho", "  errors.push(start);\n  s.expect(", "  errors.push(start + 1);\n  s.expect("),
    both("tok-erros", "stops at the first error", "para no primeiro erro", "if (token) result.tokens.push(show(token));", "if (!token) return result;\n    result.tokens.push(show(token));"),

    // tok-indent
    both("tok-indent", "one DEDENT for several blocks", "um DEDENT para vários blocos", "    levels.pop();\n    out.push('DEDENT');\n  }", "    levels.pop();\n    if (width >= levels.at(-1)) out.push('DEDENT');\n  }"),
    both("tok-indent", "doesn't check the alignment", "não confere o alinhamento", "if (width !== levels.at(-1))", "if (width < 0)"),
    both("tok-indent", "one INDENT per two spaces", "um INDENT a cada dois espaços", "    levels.push(width);\n    out.push('INDENT');", "    for (let w = levels.at(-1) + 2; w <= width; w += 2) { levels.push(w); out.push('INDENT'); }"),
    both("tok-indent", "blank lines count", "a linha em branco conta", #"if (s.match(/[ \t\r]*(#[^\n]*)?(\n|$)/)) continue;"#, ""),
    both("tok-indent", "comment lines count", "a linha só com comentário conta", #"[ \t\r]*(#[^\n]*)?(\n|$)"#, #"[ \t\r]*(\n|$)"#),
    both("tok-indent", "a line break in parentheses ends the line", "a quebra entre parênteses acaba a linha", "if (depth > 0) continue;", ""),
    both("tok-indent", "any ) leaves the parentheses", "qualquer ) sai dos parênteses", "depth = Math.max(0, depth - 1)", "depth = 0"),
    both("tok-indent", "an extra ) goes negative", "um ) a mais fica negativo", "depth = Math.max(0, depth - 1)", "depth--"),
    both("tok-indent", "forgets the blocks open at the end", "esquece os blocos abertos no fim", "for (const width of levels) if (width > 0) out.push('DEDENT');", ""),
    both("tok-indent", "forgets the last NEWLINE", "esquece o último NEWLINE", "if (!lineStart) out.push('NEWLINE');", ""),
    both("tok-indent", "a tab is worth one space", "a tabulação vale um espaço", "s.match(/ +/)", #"s.match(/[ \t]+/)"#),
    both("tok-indent", "a tab is ignored", "a tabulação é ignorada", #"if (s.check('\t'))"#, "if (width < 0)"),

    // tok-interpolacao
    both("tok-interpolacao", "plain braces aren't counted", "as chaves comuns não contam", "    modes.push({ kind: 'brace', start });\n", ""),
    both("tok-interpolacao", "whitespace in the string is skipped", "o espaço do texto é pulado", "if (!inText) s.skipWs();", "s.skipWs();"),
    both("tok-interpolacao", "the closing brace always goes back to the string", "a chave que fecha sempre volta ao texto", "closed.kind === 'code' ? 'close' : 'op:}'", "'close'"),
    both("tok-interpolacao", "the escapes stay in the text", "os escapes ficam no texto", #"text.replace(/\\(.)/g, '$1')"#, "text"),
    both("tok-interpolacao", "\\{ still opens code", "\\{ ainda abre código", #"\\["{\\])+/"#, #"\\["\\])+/"#),
    both("tok-interpolacao", "accepts any escape", "aceita qualquer escape", #"\\["{\\])+/"#, #"\\.)+/"#),
    both("tok-interpolacao", "what is open at the end isn't an error", "o que ficou aberto não é erro", "if (modes.length > 0)", "if (modes.length < 0)"),
    both("tok-interpolacao", "reports the outermost one", "aponta o de fora", "modes.at(-1).start", "modes[0].start"),
    both("tok-interpolacao", "an extra } passes", "uma } a mais passa", "if (!closed) s.error", "if (!closed) { out.push('op:}'); return; }\n    if (!closed) s.error"),
    both("tok-interpolacao", "} is special in the string", "a } é especial no texto", #"/([^"{\\]|"#, #"/([^"{}\\]|"#),
    both("tok-interpolacao", "the string stops at the line break", "o texto para na quebra de linha", #"/([^"{\\]|"#, #"/([^"{\\\n]|"#),

    // tok-parser
    both("tok-parser", "accepts a trailing comma", "aceita vírgula no fim", "do items.push(value()); while (ts.match('op', ','));", "do { if (ts.check('op', ']')) break; items.push(value()); } while (ts.match('op', ','));"),
    both("tok-parser", "the comma is optional", "a vírgula é opcional", "do items.push(value()); while (ts.match('op', ','));", "do { items.push(value()); ts.match('op', ','); } while (!ts.check('op', ']') && !ts.eof());"),
    both("tok-parser", "the keyword is a string", "a palavra-chave é um texto", "return ts.next().value === 'true';", "return ts.next().value;"),
    both("tok-parser", "every keyword is true", "toda palavra-chave é verdadeira", "return ts.next().value === 'true';", "return Boolean(ts.next().value);"),
    both("tok-parser", "the ; is optional", "o ; é opcional", "  ts.expect('op', ';');", "  ts.match('op', ';');"),
    both("tok-parser", "an unclosed block passes", "o bloco sem fim passa", "ts.expect('op', '}');", "ts.match('op', '}');"),
    both("tok-parser", "leftovers pass", "o que sobra passa", "  ts.expectEnd();\n", ""),
    both("tok-parser", "the stream doesn't know the text", "o TokenStream não conhece o texto", "new TokenStream(lex(src), src)", "new TokenStream(lex(src))"),
    both("tok-parser", "blocks don't nest", "os blocos não se encaixam", "const body = entries();", "const body = ts.check('ident') ? [entry()] : [];"),
    both("tok-parser", "an empty list isn't accepted", "a lista vazia não é aceita", "if (ts.match('op', ']')) return items;", ""),
] as [[WrongAnswer]]).flatMap { $0 }

private func both(_ id: String, _ en: String, _ pt: String, _ find: String, _ replace: String) -> [WrongAnswer] {
    [WrongAnswer(.en, id, en, find, replace), WrongAnswer(.pt, id, pt, find, replace)]
}
