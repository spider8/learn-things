import Foundation
import Testing
@testable import ParsersCore
import LearnCore

private let enBook = try! ExerciseBook.load(from: ResourceLocator.directory(for: .en))
private let ptBook = try! ExerciseBook.load(from: ResourceLocator.directory(for: .pt))
private let enRunner = ExerciseRunner(sources: try! RuntimeSources.load(for: .en), language: .en)
private let ptRunner = ExerciseRunner(sources: try! RuntimeSources.load(for: .pt), language: .pt)

/// A plausible wrong answer: the reference solution with one slice mutated the way a learner might slip up.
struct WrongAnswer: CustomTestStringConvertible, Sendable {
    let language: AppLanguage
    let id: String
    let mistake: String
    let find: String
    let replace: String

    var testDescription: String { "\(language.rawValue):\(id): \(mistake)" }
}

private func wrong(_ language: AppLanguage, _ id: String, _ mistake: String, _ find: String, _ replace: String) -> WrongAnswer {
    WrongAnswer(language: language, id: id, mistake: mistake, find: find, replace: replace)
}

private let ptTrailingComma = "{ if (s.check(']')) break; itens.push(elemento()); }"
private let enTrailingComma = "{ if (s.check(']')) break; items.push(element()); }"

private let wrongAnswers: [WrongAnswer] = [
    // English (86 mutations across all 25 exercises)
    wrong(.en, "hora", "accepts trailing garbage", "s.expectEnd();", ""),
    wrong(.en, "hora", "digit with repetition", "s.expect(/[0-9]/, 'a digit');", "s.expect(/[0-9]+/, 'a digit');"),
    wrong(.en, "literais", "false returns true", "s.expect('false'); return false;", "s.expect('false'); return true;"),
    wrong(.en, "literais", "accepts trailing garbage", "s.expectEnd();", ""),
    wrong(.en, "binario", "adds bits instead of shifting", "v = v * 2 + bit();", "v = v + bit();"),
    wrong(.en, "binario", "accepts empty input", "let v = bit();", "let v = 0;"),
    wrong(.en, "binario", "returns Infinity", "  s.expectEnd();\n  return v;", "  s.expectEnd();\n  return Infinity;"),
    wrong(.en, "numero", "accepts dot without digits", "if (s.match('.')) digits();", "if (s.match('.')) while (s.check(/[0-9]/)) s.next();"),
    wrong(.en, "numero", "accepts leading zeros", "if (s.match('0')) return;", "s.match('0');"),
    wrong(.en, "parenteses", "sums sibling depths", "max = Math.max(max, group());", "max = max + group();"),
    wrong(.en, "parenteses", "accepts trailing parenthesis", "s.expectEnd();", ""),
    wrong(.en, "listas", "accepts trailing comma", "while (s.match(',')) items.push(element());", "while (s.match(',')) \(enTrailingComma)"),
    wrong(.en, "listas", "forgets minus sign", "s.match('-');", ""),
    wrong(.en, "comandos", "accepts trailing comma in args", "while (s.match(',')) args.push(integer());", "while (s.match(',')) { if (s.check(')')) break; args.push(integer()); }"),
    wrong(.en, "comandos", "forgets empty alternative", "return { kind: 'ref', name: n };", "s.error('expected = or (');"),
    wrong(.en, "subtracao", "swaps subtraction operands", "v = op === '+' ? v + right : v - right;", "v = op === '+' ? v + right : right - v;"),
    wrong(.en, "subtracao", "only one operator", "while (s.check(/[-+]/)) {", "if (s.check(/[-+]/)) {"),
    wrong(.en, "precedencia", "only one multiplication per term", #"while (s.check(/[*\/]/)) {"#, #"if (s.check(/[*\/]/)) {"#),
    wrong(.en, "precedencia", "unclosed parenthesis", "    s.expect(')');", "    s.match(')');"),
    wrong(.en, "potencia", "left-associative power", "return base ** unary();", "return base ** primary();"),
    wrong(.en, "potencia", "unary minus without repetition", "if (tok('-')) return -unary();", "if (tok('-')) return -power();"),
    wrong(.en, "operadores", "every operator right-associative", "const right = parseExpr(BP[op] + 1);", "const right = parseExpr(BP[op]);"),
    wrong(.en, "operadores", "left-associative ternary", "const no = parseExpr(BP['?']);", "const no = parseExpr(BP['?'] + 1);"),
    wrong(.en, "posfixo", "prefix takes only primary", "if (op) return { op, arg: unary() };", "if (op) return { op, arg: primary() };"),
    wrong(.en, "posfixo", "accepts trailing comma in args", "while (s.match(',')) args.push(expr());", "while (s.match(',')) { if (s.check(')')) break; args.push(expr()); }"),
    wrong(.en, "pratt-nucleo", "loop compares the rbp", "if (!bp || bp[0] < minBp) break;", "if (!bp || bp[1] < minBp) break;"),
    wrong(.en, "pratt-nucleo", "led reads the right side with the lbp", "const right = parseExpr(INFIX[op][1]);", "const right = parseExpr(INFIX[op][0]);"),
    wrong(.en, "pratt-direita", "left-associative power", "'^': [31, 30],", "'^': [30, 31],"),
    wrong(.en, "pratt-direita", "prefix rbp below *", "'-': 25,", "'-': 15,"),
    wrong(.en, "pratt-tabela", "infix reads the right side with the lbp", "led: (left) => node(op, left, parseExpr(rbp))", "led: (left) => node(op, left, parseExpr(lbp))"),
    wrong(.en, "pratt-tabela", "prefix reads its operand from zero", "NUD[op] = () => node(op, parseExpr(rbp));", "NUD[op] = () => node(op, parseExpr(0));"),
    wrong(.en, "pratt-led", "factorial binds weaker than ^", "postfix('!', 35);", "postfix('!', 25);"),
    wrong(.en, "pratt-led", "member accepts a number", #"s.expect(/[A-Za-z_]\w*/, 'a name')"#, #"s.expect(/\w+/, 'a name')"#),
    wrong(.en, "pratt-ternario", "left-associative ternary", "return node('?', left, then, parseExpr(3));", "return node('?', left, then, parseExpr(5));"),
    wrong(.en, "pratt-ternario", "assigns to anything", #"if (!/^[A-Za-z_]\w*$/.test(left)) s.error('the left side of "=" cannot be assigned to', at);"#, ""),
    wrong(.en, "shunting", "compares with the incoming rbp", "top().rbp > lbp", "top().rbp > rbp"),
    wrong(.en, "shunting", "prefix rbp below *", "const PREFIX_RBP = 25;", "const PREFIX_RBP = 15;"),
    wrong(.en, "calculadora", "left-associative power", "if (ts.match('op', '^')) return base ** unary();", "if (ts.match('op', '^')) return base ** primary();"),
    wrong(.en, "calculadora", "unknown variable passes", "if (!Object.hasOwn(ENV.vars, t.value)) ts.error('unknown variable: ' + t.value, t);", ""),
    wrong(.en, "json", "accepts control character in string", "if (c < ' ') s.error('control character inside string');", ""),
    wrong(.en, "json", "accepts leading zeros", "-?(0|[1-9][0-9]*)", "-?[0-9]+"),
    wrong(.en, "json", "assigns keys, losing __proto__", "Object.defineProperty(obj, k, {\n        value: value(), enumerable: true, writable: true, configurable: true,\n      });", "obj[k] = value();"),
    wrong(.en, "sql", "wrong default sort direction", "dir: d ? d.value : 'ASC'", "dir: d ? d.value : 'DESC'"),
    wrong(.en, "sql", "doubled quotes not unescaped", #"if (s.match("''")) { txt += "'"; continue; }"#, ""),
    wrong(.en, "regex", "accepts reversed range", "if (to < from) s.error('reversed range: ' + from + '-' + to, pos);", ""),
    wrong(.en, "regex", "forgets ? quantifier", "const quant = s.match(/[*+?]/);", "const quant = s.match(/[*+]/);"),
    wrong(.en, "setas", "does not rewind cursor on failure", "s.pos = start;", ""),
    wrong(.en, "setas", "arrow body rejects nested arrow", "return { params: ps, body: expr() };", "return { params: ps, body: sum() };"),
    wrong(.en, "mini", "block shares outer scope", "exec(i.body, { vars: new Map(), parent: env }, output);", "exec(i.body, env, output);"),
    wrong(.en, "mini", "every operator right-associative", "b: expr(BP[t.value] + 1) };", "b: expr(BP[t.value]) };"),
    wrong(.en, "mini", "names cannot start with _", "/[A-Za-z_][A-Za-z0-9_]*/", "/[A-Za-z][A-Za-z0-9_]*/"),
    wrong(.en, "panico", "discards only one token", "      sync();", "      ts.next();"),
    wrong(.en, "panico", "does not stop at next statement", "if (ts.check('kw', 'let') || ts.check('kw', 'print')) return;", ""),
    wrong(.en, "potencia", "accepts .5", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]*\.?[0-9]+"#),
    wrong(.en, "potencia", "accepts two decimal points", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]+(\.[0-9]+)*"#),
    wrong(.en, "operadores", "minus takes the whole sum", "return -parseExpr(8);", "return -parseExpr(6);"),
    wrong(.en, "operadores", "! takes the comparison", "return !parseExpr(8);", "return !parseExpr(4);"),
    wrong(.en, "operadores", "== at the level of <", "'==': 4, '!=': 4,", "'==': 5, '!=': 5,"),
    wrong(.en, "operadores", "|| always returns a boolean", "return a || b;", "return !!(a || b);"),
    wrong(.en, "operadores", "&& always returns a boolean", "return a && b;", "return !!(a && b);"),
    wrong(.en, "posfixo", "names without capitals", "[A-Za-z_][A-Za-z0-9_]*", "[a-z_][a-z0-9_]*"),
    wrong(.en, "pratt-led", "call binds weaker than ^", "LED['('] = { lbp: 40,", "LED['('] = { lbp: 28,"),
    wrong(.en, "pratt-led", "index binds weaker than ^", "LED['['] = { lbp: 40,", "LED['['] = { lbp: 28,"),
    wrong(.en, "pratt-led", "member binds weaker than ^", "LED['.'] = { lbp: 40,", "LED['.'] = { lbp: 28,"),
    wrong(.en, "pratt-led", "first argument is not a whole expression", "parts.push(parseExpr(0));          //", "parts.push(parseExpr(11));          //"),
    wrong(.en, "calculadora", "accepts .5", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]*\.?[0-9]+"#),
    wrong(.en, "calculadora", "accepts an unclosed parenthesis", "    ts.expect('op', ')');\n    return v;", "    ts.match('op', ')');\n    return v;"),
    wrong(.en, "calculadora", "accepts an unclosed call", "      ts.expect('op', ')');\n      return ENV.fns", "      ts.match('op', ')');\n      return ENV.fns"),
    wrong(.en, "calculadora", "unknown function reported after the name", "ts.error('unknown function: ' + t.value, t);", "ts.error('unknown function: ' + t.value);"),
    wrong(.en, "json", "only refuses line breaks and tabs", "if (c < ' ')", #"if (/[\n\r\t]/.test(c))"#),
    wrong(.en, "json", "refuses DEL and U+2028", "if (c < ' ')", #"if (c < ' ' || /[\u007f\u2028]/.test(c))"#),
    wrong(.en, "sql", "LIMIT 0 becomes null", "orderBy, limit };", "orderBy, limit: limit || null };"),
    wrong(.en, "sql", "names can start with _", "[A-Za-z][A-Za-z0-9_]*", "[A-Za-z_][A-Za-z0-9_]*"),
    wrong(.en, "regex", "^ is special anywhere in the class", "if (s.check(']')) s.error(", #"if (s.check(/[\]^]/)) s.error("#),
    wrong(.en, "regex", "\\d inside the class means 0-9", #"if (s.match('\\')) return s.next();"#, #"if (s.match('\\')) return s.match('d') ? '0' : s.next();"#),
    wrong(.en, "mini", "&& always evaluates both sides", "if (n.op === '&&') return evalExpr(n.a, env) && evalExpr(n.b, env);", "if (n.op === '&&') { const a = evalExpr(n.a, env), b = evalExpr(n.b, env); return a && b; }"),
    wrong(.en, "mini", "|| always evaluates both sides", "if (n.op === '||') return evalExpr(n.a, env) || evalExpr(n.b, env);", "if (n.op === '||') { const a = evalExpr(n.a, env), b = evalExpr(n.b, env); return a || b; }"),
    wrong(.en, "parenteses", "keeps the last group, not the deepest", "max = Math.max(max, group());", "max = group();"),
    wrong(.en, "posfixo", "the comma between args is optional", "while (s.match(',')) args.push(expr());", "while (!s.check(')')) { s.match(','); args.push(expr()); }"),
    wrong(.en, "regex", "accepts a loose - at the end of the class", "if (!s.match('-')) return [from, from];", "if (s.check('-]') || !s.match('-')) return [from, from];"),
    wrong(.en, "setas", "accepts trailing comma in params", "while (tok(',')) ps.push(name());", "while (tok(',')) { if (tok(')')) return ps; ps.push(name()); }"),
    wrong(.en, "mini", "print accepts trailing comma", "while (ts.match('op', ',')) es.push(expr(0));", "while (ts.match('op', ',')) { if (ts.check('op', ';')) break; es.push(expr(0)); }"),
    wrong(.en, "mini", "the comma in print is optional", "while (ts.match('op', ',')) es.push(expr(0));", "while (!ts.check('op', ';')) { ts.match('op', ','); es.push(expr(0)); }"),
    wrong(.en, "sql", "ORDER BY accepts trailing comma", "while (ts.match('op', ',')) orderBy.push(item());", "while (ts.match('op', ',')) { if (!ts.check('ident')) break; orderBy.push(item()); }"),
    wrong(.en, "sql", "the comma in ORDER BY is optional", "while (ts.match('op', ',')) orderBy.push(item());", "while (ts.match('op', ',') || ts.check('ident')) orderBy.push(item());"),
    wrong(.en, "sql", "the comma between columns is optional", "while (ts.match('op', ',')) cols.push(ts.expect('ident').value);", "while (ts.match('op', ',') || ts.check('ident')) cols.push(ts.expect('ident').value);"),

    // Portuguese (86 mutations across all 25 exercises)
    wrong(.pt, "hora", "aceita lixo depois da hora", "s.expectEnd();", ""),
    wrong(.pt, "hora", "dígito com repetição", "s.expect(/[0-9]/, 'um dígito');", "s.expect(/[0-9]+/, 'um dígito');"),
    wrong(.pt, "literais", "false devolve true", "s.expect('false'); return false;", "s.expect('false'); return true;"),
    wrong(.pt, "literais", "aceita lixo depois do literal", "s.expectEnd();", ""),
    wrong(.pt, "binario", "soma os bits em vez de deslocar", "v = v * 2 + bit();", "v = v + bit();"),
    wrong(.pt, "binario", "aceita a entrada vazia", "let v = bit();", "let v = 0;"),
    wrong(.pt, "binario", "devolve Infinity", "  s.expectEnd();\n  return v;", "  s.expectEnd();\n  return Infinity;"),
    wrong(.pt, "numero", "aceita ponto sem dígitos", "if (s.match('.')) digitos();", "if (s.match('.')) while (s.check(/[0-9]/)) s.next();"),
    wrong(.pt, "numero", "aceita zeros à esquerda", "if (s.match('0')) return;", "s.match('0');"),
    wrong(.pt, "parenteses", "soma as profundidades dos irmãos", "max = Math.max(max, grupo());", "max = max + grupo();"),
    wrong(.pt, "parenteses", "aceita parêntese sobrando", "s.expectEnd();", ""),
    wrong(.pt, "listas", "aceita vírgula no fim", "while (s.match(',')) itens.push(elemento());", "while (s.match(',')) \(ptTrailingComma)"),
    wrong(.pt, "listas", "esquece o sinal de menos", "s.match('-');", ""),
    wrong(.pt, "comandos", "aceita vírgula no fim dos argumentos", "while (s.match(',')) args.push(inteiro());", "while (s.match(',')) { if (s.check(')')) break; args.push(inteiro()); }"),
    wrong(.pt, "comandos", "esquece a alternativa vazia", "return { tipo: 'ref', nome: n };", "s.error('esperava = ou (');"),
    wrong(.pt, "subtracao", "operandos da subtração trocados", "v = op === '+' ? v + dir : v - dir;", "v = op === '+' ? v + dir : dir - v;"),
    wrong(.pt, "subtracao", "só um operador", "while (s.check(/[-+]/)) {", "if (s.check(/[-+]/)) {"),
    wrong(.pt, "precedencia", "só uma multiplicação por termo", #"while (s.check(/[*\/]/)) {"#, #"if (s.check(/[*\/]/)) {"#),
    wrong(.pt, "precedencia", "parêntese sem fechar", "    s.expect(')');", "    s.match(')');"),
    wrong(.pt, "potencia", "potência associando à esquerda", "return base ** unario();", "return base ** primario();"),
    wrong(.pt, "potencia", "menos unário sem repetição", "if (tok('-')) return -unario();", "if (tok('-')) return -potencia();"),
    wrong(.pt, "operadores", "todo operador associa à direita", "const right = parseExpr(BP[op] + 1);", "const right = parseExpr(BP[op]);"),
    wrong(.pt, "operadores", "ternário associa à esquerda", "const nao = parseExpr(BP['?']);", "const nao = parseExpr(BP['?'] + 1);"),
    wrong(.pt, "posfixo", "prefixo pega só o primário", "if (op) return { op, arg: unario() };", "if (op) return { op, arg: primario() };"),
    wrong(.pt, "posfixo", "aceita vírgula no fim dos argumentos", "while (s.match(',')) args.push(expr());", "while (s.match(',')) { if (s.check(')')) break; args.push(expr()); }"),
    wrong(.pt, "pratt-nucleo", "o laço compara o rbp", "if (!bp || bp[0] < minBp) break;", "if (!bp || bp[1] < minBp) break;"),
    wrong(.pt, "pratt-nucleo", "o led lê a direita com o lbp", "const right = parseExpr(INFIX[op][1]);", "const right = parseExpr(INFIX[op][0]);"),
    wrong(.pt, "pratt-direita", "potência associando à esquerda", "'^': [31, 30],", "'^': [30, 31],"),
    wrong(.pt, "pratt-direita", "rbp do prefixo abaixo de *", "'-': 25,", "'-': 15,"),
    wrong(.pt, "pratt-tabela", "infixo lê a direita com o lbp", "led: (left) => node(op, left, parseExpr(rbp))", "led: (left) => node(op, left, parseExpr(lbp))"),
    wrong(.pt, "pratt-tabela", "prefixo lê o operando do zero", "NUD[op] = () => node(op, parseExpr(rbp));", "NUD[op] = () => node(op, parseExpr(0));"),
    wrong(.pt, "pratt-led", "fatorial mais fraco que ^", "postfix('!', 35);", "postfix('!', 25);"),
    wrong(.pt, "pratt-led", "membro aceita número", #"s.expect(/[A-Za-z_]\w*/, 'um nome')"#, #"s.expect(/\w+/, 'um nome')"#),
    wrong(.pt, "pratt-ternario", "ternário associa à esquerda", "return node('?', left, then, parseExpr(3));", "return node('?', left, then, parseExpr(5));"),
    wrong(.pt, "pratt-ternario", "atribui a qualquer coisa", #"if (!/^[A-Za-z_]\w*$/.test(left)) s.error('o lado esquerdo de "=" não recebe atribuição', at);"#, ""),
    wrong(.pt, "shunting", "compara com o rbp de quem chega", "top().rbp > lbp", "top().rbp > rbp"),
    wrong(.pt, "shunting", "rbp do prefixo abaixo de *", "const PREFIX_RBP = 25;", "const PREFIX_RBP = 15;"),
    wrong(.pt, "calculadora", "potência associando à esquerda", "if (ts.match('op', '^')) return base ** unario();", "if (ts.match('op', '^')) return base ** primario();"),
    wrong(.pt, "calculadora", "variável desconhecida passa", "if (!Object.hasOwn(ENV.vars, t.value)) ts.error('variável desconhecida: ' + t.value, t);", ""),
    wrong(.pt, "json", "aceita caractere de controle na string", "if (c < ' ') s.error('caractere de controle dentro de string');", ""),
    wrong(.pt, "json", "aceita zeros à esquerda", "-?(0|[1-9][0-9]*)", "-?[0-9]+"),
    wrong(.pt, "json", "atribui as chaves e perde __proto__", "Object.defineProperty(obj, k, {\n        value: valor(), enumerable: true, writable: true, configurable: true,\n      });", "obj[k] = valor();"),
    wrong(.pt, "sql", "ordem padrão errada", "dir: d ? d.value : 'ASC'", "dir: d ? d.value : 'DESC'"),
    wrong(.pt, "sql", "aspas dobradas não viram uma", #"if (s.match("''")) { txt += "'"; continue; }"#, ""),
    wrong(.pt, "regex", "aceita faixa invertida", "if (ate < de) s.error('faixa invertida: ' + de + '-' + ate, pos);", ""),
    wrong(.pt, "regex", "esquece o quantificador ?", "const quant = s.match(/[*+?]/);", "const quant = s.match(/[*+]/);"),
    wrong(.pt, "setas", "não volta o cursor ao falhar", "s.pos = inicio;", ""),
    wrong(.pt, "setas", "corpo da seta não aceita outra seta", "return { params: ps, corpo: expr() };", "return { params: ps, corpo: soma() };"),
    wrong(.pt, "mini", "bloco sem escopo próprio", "executa(i.corpo, { vars: new Map(), pai: amb }, saida);", "executa(i.corpo, amb, saida);"),
    wrong(.pt, "mini", "todo operador associa à direita", "b: expr(BP[t.value] + 1) };", "b: expr(BP[t.value]) };"),
    wrong(.pt, "mini", "nome não pode começar com _", "/[A-Za-z_][A-Za-z0-9_]*/", "/[A-Za-z][A-Za-z0-9_]*/"),
    wrong(.pt, "panico", "descarta só um token", "      sincroniza();", "      ts.next();"),
    wrong(.pt, "panico", "não para na próxima instrução", "if (ts.check('kw', 'let') || ts.check('kw', 'print')) return;", ""),
    wrong(.pt, "potencia", "aceita .5", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]*\.?[0-9]+"#),
    wrong(.pt, "potencia", "aceita dois pontos decimais", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]+(\.[0-9]+)*"#),
    wrong(.pt, "operadores", "o menos pega a soma inteira", "return -parseExpr(8);", "return -parseExpr(6);"),
    wrong(.pt, "operadores", "o ! pega a comparação", "return !parseExpr(8);", "return !parseExpr(4);"),
    wrong(.pt, "operadores", "== no nível de <", "'==': 4, '!=': 4,", "'==': 5, '!=': 5,"),
    wrong(.pt, "operadores", "|| devolve sempre booleano", "return a || b;", "return !!(a || b);"),
    wrong(.pt, "operadores", "&& devolve sempre booleano", "return a && b;", "return !!(a && b);"),
    wrong(.pt, "posfixo", "nome sem maiúsculas", "[A-Za-z_][A-Za-z0-9_]*", "[a-z_][a-z0-9_]*"),
    wrong(.pt, "pratt-led", "chamada mais fraca que ^", "LED['('] = { lbp: 40,", "LED['('] = { lbp: 28,"),
    wrong(.pt, "pratt-led", "índice mais fraco que ^", "LED['['] = { lbp: 40,", "LED['['] = { lbp: 28,"),
    wrong(.pt, "pratt-led", "membro mais fraco que ^", "LED['.'] = { lbp: 40,", "LED['.'] = { lbp: 28,"),
    wrong(.pt, "pratt-led", "primeiro argumento não é uma expressão inteira", "parts.push(parseExpr(0));          //", "parts.push(parseExpr(11));          //"),
    wrong(.pt, "calculadora", "aceita .5", #"[0-9]+(\.[0-9]+)?"#, #"[0-9]*\.?[0-9]+"#),
    wrong(.pt, "calculadora", "aceita parêntese sem fechar", "    ts.expect('op', ')');\n    return v;", "    ts.match('op', ')');\n    return v;"),
    wrong(.pt, "calculadora", "aceita chamada sem fechar", "      ts.expect('op', ')');\n      return ENV.fns", "      ts.match('op', ')');\n      return ENV.fns"),
    wrong(.pt, "calculadora", "função desconhecida apontada depois do nome", "ts.error('função desconhecida: ' + t.value, t);", "ts.error('função desconhecida: ' + t.value);"),
    wrong(.pt, "json", "só recusa quebra de linha e tab", "if (c < ' ')", #"if (/[\n\r\t]/.test(c))"#),
    wrong(.pt, "json", "recusa DEL e U+2028", "if (c < ' ')", #"if (c < ' ' || /[\u007f\u2028]/.test(c))"#),
    wrong(.pt, "sql", "LIMIT 0 vira null", "orderBy, limit };", "orderBy, limit: limit || null };"),
    wrong(.pt, "sql", "nome pode começar com _", "[A-Za-z][A-Za-z0-9_]*", "[A-Za-z_][A-Za-z0-9_]*"),
    wrong(.pt, "regex", "^ é especial em qualquer lugar da classe", "if (s.check(']')) s.error(", #"if (s.check(/[\]^]/)) s.error("#),
    wrong(.pt, "regex", "\\d dentro da classe vira 0-9", #"if (s.match('\\')) return s.next();"#, #"if (s.match('\\')) return s.match('d') ? '0' : s.next();"#),
    wrong(.pt, "mini", "&& avalia sempre os dois lados", "if (n.op === '&&') return avalia(n.a, amb) && avalia(n.b, amb);", "if (n.op === '&&') { const a = avalia(n.a, amb), b = avalia(n.b, amb); return a && b; }"),
    wrong(.pt, "mini", "|| avalia sempre os dois lados", "if (n.op === '||') return avalia(n.a, amb) || avalia(n.b, amb);", "if (n.op === '||') { const a = avalia(n.a, amb), b = avalia(n.b, amb); return a || b; }"),
    wrong(.pt, "parenteses", "guarda o último grupo, não o mais fundo", "max = Math.max(max, grupo());", "max = grupo();"),
    wrong(.pt, "posfixo", "a vírgula entre argumentos é opcional", "while (s.match(',')) args.push(expr());", "while (!s.check(')')) { s.match(','); args.push(expr()); }"),
    wrong(.pt, "regex", "aceita - solto no fim da classe", "if (!s.match('-')) return [de, de];", "if (s.check('-]') || !s.match('-')) return [de, de];"),
    wrong(.pt, "setas", "aceita vírgula no fim dos parâmetros", "while (tok(',')) ps.push(nome());", "while (tok(',')) { if (tok(')')) return ps; ps.push(nome()); }"),
    wrong(.pt, "mini", "print aceita vírgula no fim", "while (ts.match('op', ',')) es.push(expr(0));", "while (ts.match('op', ',')) { if (ts.check('op', ';')) break; es.push(expr(0)); }"),
    wrong(.pt, "mini", "a vírgula do print é opcional", "while (ts.match('op', ',')) es.push(expr(0));", "while (!ts.check('op', ';')) { ts.match('op', ','); es.push(expr(0)); }"),
    wrong(.pt, "sql", "ORDER BY aceita vírgula no fim", "while (ts.match('op', ',')) orderBy.push(item());", "while (ts.match('op', ',')) { if (!ts.check('ident')) break; orderBy.push(item()); }"),
    wrong(.pt, "sql", "a vírgula do ORDER BY é opcional", "while (ts.match('op', ',')) orderBy.push(item());", "while (ts.match('op', ',') || ts.check('ident')) orderBy.push(item());"),
    wrong(.pt, "sql", "a vírgula entre colunas é opcional", "while (ts.match('op', ',')) cols.push(ts.expect('ident').value);", "while (ts.match('op', ',') || ts.check('ident')) cols.push(ts.expect('ident').value);"),
]

@Test(arguments: AppLanguage.allCases)
func everyExerciseHasWrongAnswers(_ language: AppLanguage) {
    let book = language == .en ? enBook : ptBook
    let covered = Set(wrongAnswers.filter { $0.language == language }.map(\.id))
    #expect(covered == Set(book.exercises.map(\.id)))
}

@Test(.timeLimit(.minutes(1)), arguments: wrongAnswers)
func wrongAnswerIsRefused(_ answer: WrongAnswer) async {
    let book = answer.language == .en ? enBook : ptBook
    let runner = answer.language == .en ? enRunner : ptRunner
    let ex = book.exercise(id: answer.id)!
    #expect(ex.solution.components(separatedBy: answer.find).count == 2, "\(answer): target slice does not occur once in solution")
    let code = ex.solution.replacingOccurrences(of: answer.find, with: answer.replace)

    var failed = 0
    var compileError: CompileError?
    for await event in runner.suite(code: code, exercise: ex) {
        switch event {
        case .test(let t): if !t.passed { failed += 1 }
        case .compileFailed(let e): compileError = e
        case .finished: break
        }
    }
    #expect(compileError == nil)
    #expect(failed > 0, "\(answer): tests accepted this wrong answer")
}

/// O enunciado diz onde fica o erro de um nome desconhecido, e não se o nome é conferido antes ou
/// depois dos argumentos: as duas ordens têm de passar.
@Test(arguments: AppLanguage.allCases)
func calculatorAcceptsTheNameCheckedAfterTheArguments(_ language: AppLanguage) async {
    let ex = (language == .en ? enBook : ptBook).exercise(id: "calculadora")!
    let message = language == .en ? "unknown function" : "função desconhecida"
    let check = "      if (!Object.hasOwn(ENV.fns, t.value)) ts.error('\(message): ' + t.value, t);\n"
    let call = "      return ENV.fns[t.value](...args);"
    #expect(ex.solution.components(separatedBy: check).count == 2)
    #expect(ex.solution.components(separatedBy: call).count == 2)
    let code = ex.solution.replacingOccurrences(of: check, with: "").replacingOccurrences(of: call, with: check + call)

    var passed = 0
    for await event in (language == .en ? enRunner : ptRunner).suite(code: code, exercise: ex) {
        if case .test(let t) = event, t.passed { passed += 1 }
    }
    #expect(passed == ex.tests.count)
}
