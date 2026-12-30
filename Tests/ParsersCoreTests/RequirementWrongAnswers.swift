import LearnCore

/// Os requisitos do enunciado, um por um: cada resposta esquece só uma frase dele, ou uma linha da gramática.
/// Todas passavam antes de 30 de dezembro de 2026. A maioria aceita o que a gramática não tem e outra linguagem
/// tem: espaço, sinal, ponto decimal, `==`, aspas simples, `=` dentro da expressão.
let requirementWrongAnswers: [WrongAnswer] = [
    // binario
    WrongAnswer(.pt, "binario", "desloca com <<, que só guarda 32 bits",
        "v = v * 2 + bit();",
        "v = (v << 1) | bit();"),
    WrongAnswer(.en, "binario", "shifts with <<, which only holds 32 bits",
        "v = v * 2 + bit();",
        "v = (v << 1) | bit();"),

    // numero
    WrongAnswer(.pt, "numero", "aceita espaço no fim",
        #"""
          numero();
          s.expectEnd();
        """#,
        #"""
          numero();
          s.skipWs();
          s.expectEnd();
        """#),
    WrongAnswer(.en, "numero", "accepts a space at the end",
        #"""
          number();
          s.expectEnd();
        """#,
        #"""
          number();
          s.skipWs();
          s.expectEnd();
        """#),
    WrongAnswer(.pt, "numero", "aceita espaço no começo",
        "  const inicio = s.pos;",
        #"""
          s.skipWs();
          const inicio = s.pos;
        """#),
    WrongAnswer(.en, "numero", "accepts a space at the start",
        "  const start = s.pos;",
        #"""
          s.skipWs();
          const start = s.pos;
        """#),
    WrongAnswer(.pt, "numero", "aceita vírgula decimal",
        "if (s.match('.')) digitos();",
        "if (s.match(/[.,]/)) digitos();"),
    WrongAnswer(.en, "numero", "accepts a decimal comma",
        "if (s.match('.')) digits();",
        "if (s.match(/[.,]/)) digits();"),

    // listas
    WrongAnswer(.pt, "listas", "pula o espaço depois da vírgula",
        "while (s.match(',')) itens.push(elemento());",
        "while (s.match(',')) { s.skipWs(); itens.push(elemento()); }"),
    WrongAnswer(.en, "listas", "skips the space after the comma",
        "while (s.match(',')) items.push(element());",
        "while (s.match(',')) { s.skipWs(); items.push(element()); }"),
    WrongAnswer(.pt, "listas", "pula o espaço depois do [",
        "  s.expect('[');",
        #"""
          s.expect('[');
          s.skipWs();
        """#),
    WrongAnswer(.en, "listas", "skips the space after [",
        "  s.expect('[');",
        #"""
          s.expect('[');
          s.skipWs();
        """#),
    WrongAnswer(.pt, "listas", "recusa zero à esquerda",
        "  s.expect(/[0-9]/, 'um dígito');",
        #"""
          if (s.match('0')) return 0;
          s.expect(/[0-9]/, 'um dígito');
        """#),
    WrongAnswer(.en, "listas", "refuses a leading zero",
        "  s.expect(/[0-9]/, 'a digit');",
        #"""
          if (s.match('0')) return 0;
          s.expect(/[0-9]/, 'a digit');
        """#),
    WrongAnswer(.pt, "listas", "aceita ponto decimal",
        "while (s.check(/[0-9]/)) s.next();",
        "while (s.check(/[0-9.]/)) s.next();"),
    WrongAnswer(.en, "listas", "accepts a decimal point",
        "while (s.check(/[0-9]/)) s.next();",
        "while (s.check(/[0-9.]/)) s.next();"),
    WrongAnswer(.pt, "listas", "aceita o sinal de mais",
        #"""
        /[-0-9]/)) return inteiro();
          s.error('esperava um inteiro ou uma lista');
        }

        function inteiro(): number {
          const inicio = s.pos;
          s.match('-');
        """#,
        #"""
        /[-+0-9]/)) return inteiro();
          s.error('esperava um inteiro ou uma lista');
        }

        function inteiro(): number {
          const inicio = s.pos;
          s.match(/[-+]/);
        """#),
    WrongAnswer(.en, "listas", "accepts a plus sign",
        #"""
        /[-0-9]/)) return integer();
          s.error('expected an integer or a list');
        }

        function integer(): number {
          const start = s.pos;
          s.match('-');
        """#,
        #"""
        /[-+0-9]/)) return integer();
          s.error('expected an integer or a list');
        }

        function integer(): number {
          const start = s.pos;
          s.match(/[-+]/);
        """#),

    // comandos
    WrongAnswer(.pt, "comandos", "pula os espaços em volta do =",
        "  if (s.match('=')) {",
        #"""
          s.skipWs();
          if (s.match('=')) {
            s.skipWs();
        """#),
    WrongAnswer(.en, "comandos", "skips the spaces around =",
        "  if (s.match('=')) {",
        #"""
          s.skipWs();
          if (s.match('=')) {
            s.skipWs();
        """#),
    WrongAnswer(.pt, "comandos", "pula o espaço depois da vírgula",
        "while (s.match(',')) args.push(inteiro());",
        "while (s.match(',')) { s.skipWs(); args.push(inteiro()); }"),
    WrongAnswer(.en, "comandos", "skips the space after the comma",
        "while (s.match(',')) args.push(integer());",
        "while (s.match(',')) { s.skipWs(); args.push(integer()); }"),
    WrongAnswer(.pt, "comandos", "o inteiro leva sinal",
        "/[0-9]+/",
        "/-?[0-9]+/"),
    WrongAnswer(.en, "comandos", "the integer takes a sign",
        "/[0-9]+/",
        "/-?[0-9]+/"),
    WrongAnswer(.pt, "comandos", "recusa zero à esquerda",
        "/[0-9]+/",
        "/0|[1-9][0-9]*/"),
    WrongAnswer(.en, "comandos", "refuses a leading zero",
        "/[0-9]+/",
        "/0|[1-9][0-9]*/"),
    WrongAnswer(.pt, "comandos", "aceita ; no fim",
        "  const c = comando();",
        #"""
          const c = comando();
          s.match(';');
        """#),
    WrongAnswer(.en, "comandos", "accepts ; at the end",
        "  const c = command();",
        #"""
          const c = command();
          s.match(';');
        """#),

    // subtracao
    WrongAnswer(.pt, "subtracao", "aceita ponto decimal",
        "/[0-9]+/",
        #"/[0-9]+(\.[0-9]+)?/"#),
    WrongAnswer(.en, "subtracao", "accepts a decimal point",
        "/[0-9]+/",
        #"/[0-9]+(\.[0-9]+)?/"#),
    WrongAnswer(.pt, "subtracao", "pula o espaço antes do número",
        "  return Number(s.expect(/[0-9]+/",
        #"""
          s.skipWs();
          return Number(s.expect(/[0-9]+/
        """#),
    WrongAnswer(.en, "subtracao", "skips the space before a number",
        "  return Number(s.expect(/[0-9]+/",
        #"""
          s.skipWs();
          return Number(s.expect(/[0-9]+/
        """#),
    WrongAnswer(.pt, "subtracao", "recusa zero à esquerda",
        "/[0-9]+/",
        "/0|[1-9][0-9]*/"),
    WrongAnswer(.en, "subtracao", "refuses a leading zero",
        "/[0-9]+/",
        "/0|[1-9][0-9]*/"),

    // precedencia
    WrongAnswer(.pt, "precedencia", "pula os espaços",
        #"""
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = fator();
            v = op === '*' ? v * r : v / r;
          }
          return v;
        }

        function fator(): number {
        """#,
        #"""
          while (s.skipWs(), s.check(/[*\/]/)) {
            const op = s.next();
            const r = fator();
            v = op === '*' ? v * r : v / r;
          }
          return v;
        }

        function fator(): number {
          s.skipWs();
        """#),
    WrongAnswer(.en, "precedencia", "skips the spaces",
        #"""
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = factor();
            v = op === '*' ? v * r : v / r;
          }
          return v;
        }

        function factor(): number {
        """#,
        #"""
          while (s.skipWs(), s.check(/[*\/]/)) {
            const op = s.next();
            const r = factor();
            v = op === '*' ? v * r : v / r;
          }
          return v;
        }

        function factor(): number {
          s.skipWs();
        """#),
    WrongAnswer(.pt, "precedencia", "aceita menos unário",
        "function fator(): number {",
        #"""
        function fator(): number {
          if (s.match('-')) return -fator();
        """#),
    WrongAnswer(.en, "precedencia", "accepts a unary minus",
        "function factor(): number {",
        #"""
        function factor(): number {
          if (s.match('-')) return -factor();
        """#),
    WrongAnswer(.pt, "precedencia", "aceita mais unário",
        "function fator(): number {",
        #"""
        function fator(): number {
          s.match('+');
        """#),
    WrongAnswer(.en, "precedencia", "accepts a unary plus",
        "function factor(): number {",
        #"""
        function factor(): number {
          s.match('+');
        """#),
    WrongAnswer(.pt, "precedencia", "aceita ponto decimal",
        "/[0-9]+/",
        #"/[0-9]+(\.[0-9]+)?/"#),
    WrongAnswer(.en, "precedencia", "accepts a decimal point",
        "/[0-9]+/",
        #"/[0-9]+(\.[0-9]+)?/"#),

    // potencia
    WrongAnswer(.pt, "potencia", "só pula o espaço comum",
        #"""
          s.skipWs();
          return s.match(p);
        """#,
        #"""
          while (s.match(' '));
          return s.match(p);
        """#),
    WrongAnswer(.en, "potencia", "skips only the plain space",
        #"""
          s.skipWs();
          return s.match(p);
        """#,
        #"""
          while (s.match(' '));
          return s.match(p);
        """#),

    // posfixo
    WrongAnswer(.pt, "posfixo", "pula o espaço depois da vírgula",
        "while (s.match(',')) args.push(expr());",
        "while (s.match(',')) { s.skipWs(); args.push(expr()); }"),
    WrongAnswer(.en, "posfixo", "skips the space after the comma",
        "while (s.match(',')) args.push(expr());",
        "while (s.match(',')) { s.skipWs(); args.push(expr()); }"),
    WrongAnswer(.pt, "posfixo", "pula os espaços dentro dos colchetes",
        #"""
              const i = expr();

        """#,
        #"""
              s.skipWs();
              const i = expr();
              s.skipWs();

        """#),
    WrongAnswer(.en, "posfixo", "skips the spaces inside the brackets",
        #"""
              const i = expr();

        """#,
        #"""
              s.skipWs();
              const i = expr();
              s.skipWs();

        """#),
    WrongAnswer(.pt, "posfixo", "número não recebe sufixo",
        #"""
            } else if (s.match('[')) {
              const i = expr();
              s.expect(']');
              no = { indice: i, de: no };
            } else if (s.match('(')) {
        """#,
        #"""
            } else if (!('num' in no) && s.match('[')) {
              const i = expr();
              s.expect(']');
              no = { indice: i, de: no };
            } else if (!('num' in no) && s.match('(')) {
        """#),
    WrongAnswer(.en, "posfixo", "a number takes no suffix",
        #"""
            } else if (s.match('[')) {
              const i = expr();
              s.expect(']');
              node = { index: i, of: node };
            } else if (s.match('(')) {
        """#,
        #"""
            } else if (!('num' in node) && s.match('[')) {
              const i = expr();
              s.expect(']');
              node = { index: i, of: node };
            } else if (!('num' in node) && s.match('(')) {
        """#),
    WrongAnswer(.pt, "posfixo", "o índice aceita uma lista",
        #"""
              const i = expr();

        """#,
        #"""
              let i = expr();
              while (s.match(',')) i = expr();

        """#),
    WrongAnswer(.en, "posfixo", "the index accepts a list",
        #"""
              const i = expr();

        """#,
        #"""
              let i = expr();
              while (s.match(',')) i = expr();

        """#),
    WrongAnswer(.pt, "posfixo", "recusa zero à esquerda",
        "s.expect(/[0-9]+/, 'um número')",
        "s.expect(/0|[1-9][0-9]*/, 'um número')"),
    WrongAnswer(.en, "posfixo", "refuses a leading zero",
        "s.expect(/[0-9]+/, 'a number')",
        "s.expect(/0|[1-9][0-9]*/, 'a number')"),

    // pratt-nucleo
    WrongAnswer(.pt, "pratt-nucleo", "só pula o espaço comum",
        #"""
        function peekOp(): string | null {
          s.skipWs();
        """#,
        #"""
        function peekOp(): string | null {
          while (s.match(' '));
        """#),
    WrongAnswer(.en, "pratt-nucleo", "skips only the plain space",
        #"""
        function peekOp(): string | null {
          s.skipWs();
        """#,
        #"""
        function peekOp(): string | null {
          while (s.match(' '));
        """#),
    WrongAnswer(.pt, "pratt-nucleo", "aceita menos na frente",
        #"""
        function nud(): string {
          s.skipWs();
        """#,
        #"""
        function nud(): string {
          s.skipWs();
          if (s.match('-')) return '-' + nud();
        """#),
    WrongAnswer(.en, "pratt-nucleo", "accepts a minus in front",
        #"""
        function nud(): string {
          s.skipWs();
        """#,
        #"""
        function nud(): string {
          s.skipWs();
          if (s.match('-')) return '-' + nud();
        """#),
    WrongAnswer(.pt, "pratt-nucleo", "aceita ponto decimal",
        "/[0-9]+/",
        #"/[0-9]+(\.[0-9]+)?/"#),
    WrongAnswer(.en, "pratt-nucleo", "accepts a decimal point",
        "/[0-9]+/",
        #"/[0-9]+(\.[0-9]+)?/"#),

    // pratt-direita
    WrongAnswer(.pt, "pratt-direita", "o menos no expoente leva a multiplicação",
        "return node(op, parseExpr(PREFIX[op]));",
        "return node(op, parseExpr(s.pos > 1 && s.src.slice(0, s.pos - 1).trimEnd().endsWith('^') ? 15 : PREFIX[op]));"),
    WrongAnswer(.en, "pratt-direita", "the minus in the exponent takes the multiplication",
        "return node(op, parseExpr(PREFIX[op]));",
        "return node(op, parseExpr(s.pos > 1 && s.src.slice(0, s.pos - 1).trimEnd().endsWith('^') ? 15 : PREFIX[op]));"),

    // pratt-tabela
    WrongAnswer(.pt, "pratt-tabela", "% mais fraco que *",
        "infix('%', 20, 21)",
        "infix('%', 18, 19)"),
    WrongAnswer(.en, "pratt-tabela", "% binds weaker than *",
        "infix('%', 20, 21)",
        "infix('%', 18, 19)"),
    WrongAnswer(.pt, "pratt-tabela", "o - não aceita !",
        "prefix('-', 25);",
        "NUD['-'] = () => { s.skipWs(); if (s.check('!')) s.error('x'); return node('-', parseExpr(25)); };"),
    WrongAnswer(.en, "pratt-tabela", "- does not take !",
        "prefix('-', 25);",
        "NUD['-'] = () => { s.skipWs(); if (s.check('!')) s.error('x'); return node('-', parseExpr(25)); };"),
    WrongAnswer(.pt, "pratt-tabela", "o ^ não aceita prefixo à direita",
        "infix('^', 31, 30);",
        "LED['^'] = { lbp: 31, led: (left) => { s.skipWs(); if (s.check('-')) s.error('x'); return node('^', left, parseExpr(30)); } };"),
    WrongAnswer(.en, "pratt-tabela", "^ does not take a prefix on the right",
        "infix('^', 31, 30);",
        "LED['^'] = { lbp: 31, led: (left) => { s.skipWs(); if (s.check('-')) s.error('x'); return node('^', left, parseExpr(30)); } };"),

    // pratt-led
    WrongAnswer(.pt, "pratt-led", "nada vem depois do !",
        "led: (left) => node(left, op) };",
        #"led: (left) => { s.skipWs(); if (s.check(/[(\[.]/)) s.error('x'); return node(left, op); } };"#),
    WrongAnswer(.en, "pratt-led", "nothing can follow !",
        "led: (left) => node(left, op) };",
        #"led: (left) => { s.skipWs(); if (s.check(/[(\[.]/)) s.error('x'); return node(left, op); } };"#),
    WrongAnswer(.pt, "pratt-led", "o índice aceita uma lista",
        #"""
          const index = parseExpr(0);
          s.skipWs();
        """#,
        #"""
          let index = parseExpr(0);
          s.skipWs();
          while (s.match(',')) { index = parseExpr(0); s.skipWs(); }
        """#),
    WrongAnswer(.en, "pratt-led", "the index accepts a list",
        #"""
          const index = parseExpr(0);
          s.skipWs();
        """#,
        #"""
          let index = parseExpr(0);
          s.skipWs();
          while (s.match(',')) { index = parseExpr(0); s.skipWs(); }
        """#),

    // pratt-ternario
    WrongAnswer(.pt, "pratt-ternario", "exige espaço em volta de ? e <",
        "    const op = s.check(TOKEN);",
        #"""
            if (at > 0 && !/[\s)(]/.test(s.src[at - 1]) && s.check(/[<>?:]/)) s.error('x');
            const op = s.check(TOKEN);
        """#),
    WrongAnswer(.en, "pratt-ternario", "wants spaces around ? and <",
        "    const op = s.check(TOKEN);",
        #"""
            if (at > 0 && !/[\s)(]/.test(s.src[at - 1]) && s.check(/[<>?:]/)) s.error('x');
            const op = s.check(TOKEN);
        """#),

    // shunting
    WrongAnswer(.pt, "shunting", "exige espaço antes do operador",
        #"    const op = s.check(/[-+*\/^]/);"#,
        #"    const op = s.pos === s.src.length || /[\s)]/.test(s.src[s.pos - 1]) || s.check(/[)+*]/) ? s.check(/[-+*\/^]/) : null;"#),
    WrongAnswer(.en, "shunting", "wants a space before the operator",
        #"    const op = s.check(/[-+*\/^]/);"#,
        #"    const op = s.pos === s.src.length || /[\s)]/.test(s.src[s.pos - 1]) || s.check(/[)+*]/) ? s.check(/[-+*\/^]/) : null;"#),
    WrongAnswer(.pt, "shunting", "o menos não aceita parêntese",
        "else if (s.match('-')) operators.push({ op: '-', rbp: PREFIX_RBP, unary: true });",
        #"else if (s.check(/-\s*[-0-9]/)) (s.next(), operators.push({ op: '-', rbp: PREFIX_RBP, unary: true }));"#),
    WrongAnswer(.en, "shunting", "the minus does not take a parenthesis",
        "else if (s.match('-')) operators.push({ op: '-', rbp: PREFIX_RBP, unary: true });",
        #"else if (s.check(/-\s*[-0-9]/)) (s.next(), operators.push({ op: '-', rbp: PREFIX_RBP, unary: true }));"#),
    WrongAnswer(.pt, "shunting", "o - depois do ) vira prefixo",
        #"""
              operators.pop();
              s.next();
            } else {
        """#,
        #"""
              operators.pop();
              s.next();
              s.skipWs();
              if (s.check('-')) wantOperand = true;
            } else {
        """#),
    WrongAnswer(.en, "shunting", "the - after ) becomes a prefix",
        #"""
              operators.pop();
              s.next();
            } else {
        """#,
        #"""
              operators.pop();
              s.next();
              s.skipWs();
              if (s.check('-')) wantOperand = true;
            } else {
        """#),

    // operadores
    WrongAnswer(.pt, "operadores", "a condição precisa ser exatamente true",
        "left = left ? sim : nao;",
        "left = left === true ? sim : nao;"),
    WrongAnswer(.en, "operadores", "the condition must be exactly true",
        "left = left ? yes : no;",
        "left = left === true ? yes : no;"),
    WrongAnswer(.pt, "operadores", "o resto nunca é negativo",
        "return a % b;",
        "return ((a as number) % b + b) % b;"),
    WrongAnswer(.en, "operadores", "the remainder is never negative",
        "return a % b;",
        "return ((a as number) % b + b) % b;"),
    WrongAnswer(.pt, "operadores", "a divisão perde a fração",
        "return a / b;",
        "return Math.floor(a / b);"),
    WrongAnswer(.en, "operadores", "division drops the fraction",
        "return a / b;",
        "return Math.floor(a / b);"),

    // calculadora
    WrongAnswer(.pt, "calculadora", "o ( precisa encostar no nome da função",
        "    } else if ((m = s.match(/[a-zA-Z][a-zA-Z0-9_]*/))) {",
        #"""
            } else if ((m = s.match(/[a-zA-Z][a-zA-Z0-9_]*/))) {
              if (Object.hasOwn(ENV.fns, m) && !s.check('(')) s.error('x', start);
        """#),
    WrongAnswer(.en, "calculadora", "the ( must touch the function name",
        "    } else if ((m = s.match(/[a-zA-Z][a-zA-Z0-9_]*/))) {",
        #"""
            } else if ((m = s.match(/[a-zA-Z][a-zA-Z0-9_]*/))) {
              if (Object.hasOwn(ENV.fns, m) && !s.check('(')) s.error('x', start);
        """#),
    WrongAnswer(.pt, "calculadora", "nomes ignoram maiúsculas",
        #"""
        value: m, start, end: s.pos });
            } else if ((m = s.match(/[-+*
        """#,
        #"""
        value: m.toLowerCase(), start, end: s.pos });
            } else if ((m = s.match(/[-+*
        """#),
    WrongAnswer(.en, "calculadora", "names ignore case",
        #"""
        value: m, start, end: s.pos });
            } else if ((m = s.match(/[-+*
        """#,
        #"""
        value: m.toLowerCase(), start, end: s.pos });
            } else if ((m = s.match(/[-+*
        """#),
    WrongAnswer(.pt, "calculadora", "o parêntese multiplica sozinho",
        "  while ((t = ts.match('op', '*') || ts.match('op', '/'))) {",
        "  while ((t = ts.match('op', '*') || ts.match('op', '/') || (ts.check('op', '(') && { value: '*' }))) {"),
    WrongAnswer(.en, "calculadora", "a parenthesis multiplies by itself",
        "  while ((t = ts.match('op', '*') || ts.match('op', '/'))) {",
        "  while ((t = ts.match('op', '*') || ts.match('op', '/') || (ts.check('op', '(') && { value: '*' }))) {"),
    WrongAnswer(.pt, "calculadora", "só pula o espaço comum",
        #"""
            s.skipWs();
            if (s.eof()) break;
        """#,
        #"""
            while (s.match(' '));
            if (s.eof()) break;
        """#),
    WrongAnswer(.en, "calculadora", "skips only the plain space",
        #"""
            s.skipWs();
            if (s.eof()) break;
        """#,
        #"""
            while (s.match(' '));
            if (s.eof()) break;
        """#),
    WrongAnswer(.pt, "calculadora", "aceita expoente como 2e3",
        #"/[0-9]+(\.[0-9]+)?/"#,
        "/[0-9]+([.][0-9]+)?(e[0-9]+)?/"),
    WrongAnswer(.en, "calculadora", "accepts an exponent such as 2e3",
        #"/[0-9]+(\.[0-9]+)?/"#,
        "/[0-9]+([.][0-9]+)?(e[0-9]+)?/"),
    WrongAnswer(.pt, "calculadora", "o menos no expoente deixa a potência de fora",
        "return base ** unario();",
        "return base ** (ts.match('op', '-') ? -primario() : potencia());"),
    WrongAnswer(.en, "calculadora", "the minus in the exponent leaves the power out",
        "return base ** unary();",
        "return base ** (ts.match('op', '-') ? -primary() : power());"),

    // json
    WrongAnswer(.pt, "json", "escapes ignoram maiúsculas",
        #"""
            } else if (Object.hasOwn(ESC, e)) {
              out += ESC[e];
        """#,
        #"""
            } else if (Object.hasOwn(ESC, e.toLowerCase())) {
              out += ESC[e.toLowerCase()];
        """#),
    WrongAnswer(.en, "json", "escapes ignore case",
        #"""
            } else if (Object.hasOwn(ESC, e)) {
              out += ESC[e];
        """#,
        #"""
            } else if (Object.hasOwn(ESC, e.toLowerCase())) {
              out += ESC[e.toLowerCase()];
        """#),
    WrongAnswer(.pt, "json", "aceita True e NULL",
        #"""
            default:

        """#,
        #"""
            case 'T': case 'F': case 'N': return ({ true: true, false: false, null: null } as any)[s.expect(/true|false|null/i, 'x').toLowerCase()];
            default:

        """#),
    WrongAnswer(.en, "json", "accepts True and NULL",
        #"""
            default:

        """#,
        #"""
            case 'T': case 'F': case 'N': return ({ true: true, false: false, null: null } as any)[s.expect(/true|false|null/i, 'x').toLowerCase()];
            default:

        """#),
    WrongAnswer(.pt, "json", "aceita chave sem aspas",
        "      const k = string();",
        "      const k = s.match(/[a-z]+/) ?? string();"),
    WrongAnswer(.en, "json", "accepts keys without quotes",
        "      const k = string();",
        "      const k = s.match(/[a-z]+/) ?? string();"),
    WrongAnswer(.pt, "json", "aceita \\u{41}",
        "      const h = s.expect(/[0-9a-fA-F]{4}/, '4 dígitos hexadecimais');",
        #"      const h = s.match(/\{[0-9a-f]+\}/)?.slice(1, -1) ?? s.expect(/[0-9a-fA-F]{4}/, '4 dígitos hexadecimais');"#),
    WrongAnswer(.en, "json", "accepts \\u{41}",
        "      const h = s.expect(/[0-9a-fA-F]{4}/, '4 hexadecimal digits');",
        #"      const h = s.match(/\{[0-9a-f]+\}/)?.slice(1, -1) ?? s.expect(/[0-9a-fA-F]{4}/, '4 hexadecimal digits');"#),
    WrongAnswer(.pt, "json", "vírgula na frente num array",
        #"""
          s.expect('[');
          const arr: Json[] = [];
          s.skipWs();
        """#,
        #"""
          s.expect('[');
          const arr: Json[] = [];
          s.skipWs();
          if (s.match(',')) s.skipWs();
        """#),
    WrongAnswer(.en, "json", "leading comma in an array",
        #"""
          s.expect('[');
          const arr: Json[] = [];
          s.skipWs();
        """#,
        #"""
          s.expect('[');
          const arr: Json[] = [];
          s.skipWs();
          if (s.match(',')) s.skipWs();
        """#),

    // sql
    WrongAnswer(.pt, "sql", "exige espaço depois do operador",
        "    } else if ((m = s.match(/<>|!=|<=|>=|[=<>*,;()]/))) {",
        #"""
            } else if ((m = s.match(/<>|!=|<=|>=|[=<>*,;()]/))) {
              if (/[=<>]/.test(m) && !s.check(/\s/) ) s.error('x', start);
        """#),
    WrongAnswer(.en, "sql", "wants a space after the operator",
        "    } else if ((m = s.match(/<>|!=|<=|>=|[=<>*,;()]/))) {",
        #"""
            } else if ((m = s.match(/<>|!=|<=|>=|[=<>*,;()]/))) {
              if (/[=<>]/.test(m) && !s.check(/\s/) ) s.error('x', start);
        """#),
    WrongAnswer(.pt, "sql", "aceita ponto decimal",
        "s.match(/[0-9]+/)",
        #"s.match(/[0-9]+(\.[0-9]+)?/)"#),
    WrongAnswer(.en, "sql", "accepts a decimal point",
        "s.match(/[0-9]+/)",
        #"s.match(/[0-9]+(\.[0-9]+)?/)"#),
    WrongAnswer(.pt, "sql", "aceita número negativo",
        "s.match(/[0-9]+/)",
        "s.match(/-?[0-9]+/)"),
    WrongAnswer(.en, "sql", "accepts a negative number",
        "s.match(/[0-9]+/)",
        "s.match(/-?[0-9]+/)"),
    WrongAnswer(.pt, "sql", "aceita aspas duplas",
        "    } else s.error('caractere inesperado');",
        #"""
            } else if ((m = s.match(/"[^"]*"/))) push('str', m.slice(1, -1), start);
            else s.error('caractere inesperado');
        """#),
    WrongAnswer(.en, "sql", "accepts double quotes",
        "    } else s.error('unexpected character');",
        #"""
            } else if ((m = s.match(/"[^"]*"/))) push('str', m.slice(1, -1), start);
            else s.error('unexpected character');
        """#),
    WrongAnswer(.pt, "sql", "palavra-chave dentro do texto sai em maiúsculas",
        "      push('str', txt, start);",
        "      push('str', KW.has(txt.toUpperCase()) ? txt.toUpperCase() : txt, start);"),
    WrongAnswer(.en, "sql", "a keyword inside the text comes out in capitals",
        "      push('str', txt, start);",
        "      push('str', KW.has(txt.toUpperCase()) ? txt.toUpperCase() : txt, start);"),
    WrongAnswer(.pt, "sql", "o texto não aceita quebra de linha",
        "        txt += s.next();",
        #"""
                if (s.check('\n')) s.error('x', start);
                txt += s.next();
        """#),
    WrongAnswer(.en, "sql", "the text cannot hold a line break",
        "        txt += s.next();",
        #"""
                if (s.check('\n')) s.error('x', start);
                txt += s.next();
        """#),
    WrongAnswer(.pt, "sql", "NOT antes de parêntese leva o AND",
        "  if (ts.match('kw', 'NOT')) return { op: 'NOT', expr: neg() };",
        "  if (ts.match('kw', 'NOT')) return { op: 'NOT', expr: ts.check('op', '(') ? cond() : neg() };"),
    WrongAnswer(.en, "sql", "NOT before a parenthesis takes the AND",
        "  if (ts.match('kw', 'NOT')) return { op: 'NOT', expr: neg() };",
        "  if (ts.match('kw', 'NOT')) return { op: 'NOT', expr: ts.check('op', '(') ? cond() : neg() };"),
    WrongAnswer(.pt, "sql", "aceita ==",
        #"""
        /<>|!=|<=|>=|[=<>*,;()]/))) {
              push('op', m === '!=' ? '<>' : m
        """#,
        #"""
        /<>|!=|<=|>=|==|[=<>*,;()]/))) {
              push('op', m === '!=' ? '<>' : m === '==' ? '=' : m
        """#),
    WrongAnswer(.en, "sql", "accepts ==",
        #"""
        /<>|!=|<=|>=|[=<>*,;()]/))) {
              push('op', m === '!=' ? '<>' : m
        """#,
        #"""
        /<>|!=|<=|>=|==|[=<>*,;()]/))) {
              push('op', m === '!=' ? '<>' : m === '==' ? '=' : m
        """#),
    WrongAnswer(.pt, "sql", "ORDER BY aceita posição",
        #"""
          const col = ts.expect('ident').value;
          const d
        """#,
        #"""
          const col = (ts.match('num') ?? ts.expect('ident')).value;
          const d
        """#),
    WrongAnswer(.en, "sql", "ORDER BY accepts a position",
        #"""
          const col = ts.expect('ident').value;
          const d
        """#,
        #"""
          const col = (ts.match('num') ?? ts.expect('ident')).value;
          const d
        """#),
    WrongAnswer(.pt, "sql", "compara com NULL usando =",
        "  if (t.type === 'str')   {",
        #"""
          if (t.type === 'kw' && t.value === 'NULL') { ts.next(); return { str: 'NULL' }; }
          if (t.type === 'str')   {
        """#),
    WrongAnswer(.en, "sql", "compares with NULL using =",
        "  if (t.type === 'str')   {",
        #"""
          if (t.type === 'kw' && t.value === 'NULL') { ts.next(); return { str: 'NULL' }; }
          if (t.type === 'str')   {
        """#),
    WrongAnswer(.pt, "sql", "aceita tabela.coluna",
        "/[A-Za-z][A-Za-z0-9_]*/",
        "/[A-Za-z][A-Za-z0-9_.]*/"),
    WrongAnswer(.en, "sql", "accepts table.column",
        "/[A-Za-z][A-Za-z0-9_]*/",
        "/[A-Za-z][A-Za-z0-9_.]*/"),

    // regex
    WrongAnswer(.pt, "regex", "\\n vira quebra de linha",
        "{ lit: c };",
        #"{ lit: c === 'n' ? '\n' : c === 't' ? '\t' : c };"#),
    WrongAnswer(.en, "regex", "\\n becomes a line break",
        "{ lit: c };",
        #"{ lit: c === 'n' ? '\n' : c === 't' ? '\t' : c };"#),
    WrongAnswer(.pt, "regex", "\\w vira classe",
        #"""
            const c = s.next();

        """#,
        #"""
            const c = s.next();
            if (c === 'w') return { classe: [['a', 'z'], ['A', 'Z'], ['0', '9'], ['_', '_']], neg: false };

        """#),
    WrongAnswer(.en, "regex", "\\w becomes a class",
        #"""
            const c = s.next();

        """#,
        #"""
            const c = s.next();
            if (c === 'w') return { class: [['a', 'z'], ['A', 'Z'], ['0', '9'], ['_', '_']], neg: false };

        """#),
    WrongAnswer(.pt, "regex", "\\D vira classe negada",
        #"""
            const c = s.next();

        """#,
        #"""
            const c = s.next();
            if (c === 'D') return { classe: [['0', '9']], neg: true };

        """#),
    WrongAnswer(.en, "regex", "\\D becomes a negated class",
        #"""
            const c = s.next();

        """#,
        #"""
            const c = s.next();
            if (c === 'D') return { class: [['0', '9']], neg: true };

        """#),
    WrongAnswer(.pt, "regex", "\\n dentro da classe vira quebra de linha",
        #"  if (s.match('\\')) return s.next();"#,
        #"  if (s.match('\\')) { const c = s.next(); return c === 'n' ? '\n' : c; }"#),
    WrongAnswer(.en, "regex", "\\n inside the class becomes a line break",
        #"  if (s.match('\\')) return s.next();"#,
        #"  if (s.match('\\')) { const c = s.next(); return c === 'n' ? '\n' : c; }"#),
    WrongAnswer(.pt, "regex", "[ dentro da classe é erro",
        "  if (s.check(']')) s.error(",
        #"  if (s.check(/[\]\[]/)) s.error("#),
    WrongAnswer(.en, "regex", "[ inside the class is an error",
        "  if (s.check(']')) s.error(",
        #"  if (s.check(/[\]\[]/)) s.error("#),
    WrongAnswer(.pt, "regex", "{2} é quantificador",
        "  const quant = s.match(/[*+?]/);",
        #"  const quant = s.match(/[*+?]|\{[0-9,]+\}/);"#),
    WrongAnswer(.en, "regex", "{2} is a quantifier",
        "  const quant = s.match(/[*+?]/);",
        #"  const quant = s.match(/[*+?]|\{[0-9,]+\}/);"#),
    WrongAnswer(.pt, "regex", "{ é especial",
        #"/[*+?\]^$]/"#,
        #"/[*+?\]^${}]/"#),
    WrongAnswer(.en, "regex", "{ is special",
        #"/[*+?\]^$]/"#,
        #"/[*+?\]^${}]/"#),
    WrongAnswer(.pt, "regex", "a faixa não termina em escape",
        "  const ate = cchar();",
        #"""
          if (s.check('\\')) s.error('x');
          const ate = cchar();
        """#),
    WrongAnswer(.en, "regex", "a range cannot end in an escape",
        "  const to = cchar();",
        #"""
          if (s.check('\\')) s.error('x');
          const to = cchar();
        """#),
    WrongAnswer(.pt, "regex", "o escape não abre faixa",
        #"""
          const de = cchar();
          if (!s.match('-'))
        """#,
        #"""
          const esc = s.check('\\');
          const de = cchar();
          if (esc || !s.match('-'))
        """#),
    WrongAnswer(.en, "regex", "an escape cannot open a range",
        #"""
          const from = cchar();
          if (!s.match('-'))
        """#,
        #"""
          const esc = s.check('\\');
          const from = cchar();
          if (esc || !s.match('-'))
        """#),
    WrongAnswer(.pt, "regex", "aceita (?:",
        #"""
          if (s.match('(')) {

        """#,
        #"""
          if (s.match('(')) {
            s.match('?:');

        """#),
    WrongAnswer(.en, "regex", "accepts (?:",
        #"""
          if (s.match('(')) {

        """#,
        #"""
          if (s.match('(')) {
            s.match('?:');

        """#),
    WrongAnswer(.pt, "regex", "a ordem da faixa ignora maiúsculas",
        "  if (ate < de)",
        "  if (ate.toLowerCase() < de.toLowerCase())"),
    WrongAnswer(.en, "regex", "the range order ignores case",
        "  if (to < from)",
        "  if (to.toLowerCase() < from.toLowerCase())"),

    // setas
    WrongAnswer(.pt, "setas", "a seta cabe em qualquer operando",
        "function atomo(): Expr {",
        #"""
        function atomo(): Expr {
          const ps = tenta(cabecalho);
          if (ps !== null) return { params: ps, corpo: expr() };
        """#),
    WrongAnswer(.en, "setas", "an arrow fits in any operand",
        "function atom(): Expr {",
        #"""
        function atom(): Expr {
          const ps = attempt(header);
          if (ps !== null) return { params: ps, body: expr() };
        """#),
    WrongAnswer(.pt, "setas", "só pula o espaço comum",
        #"""
        function tok(p: string | RegExp): string | null {
          s.skipWs();
        """#,
        #"""
        function tok(p: string | RegExp): string | null {
          while (s.match(' '));
        """#),
    WrongAnswer(.en, "setas", "skips only the plain space",
        #"""
        function tok(p: string | RegExp): string | null {
          s.skipWs();
        """#,
        #"""
        function tok(p: string | RegExp): string | null {
          while (s.match(' '));
        """#),
    WrongAnswer(.pt, "setas", "aceita = > separados",
        "  s.expect('=>');",
        #"""
          s.expect('=');
          s.skipWs();
          s.expect('>');
        """#),
    WrongAnswer(.en, "setas", "accepts = > apart",
        "  s.expect('=>');",
        #"""
          s.expect('=');
          s.skipWs();
          s.expect('>');
        """#),
    WrongAnswer(.pt, "setas", "aceita divisão",
        "  while (tok('*')) e = ['*', e, atomo()];",
        #"""
          let op;
          while ((op = tok(/[*\/]/))) e = [op, e, atomo()];
        """#),
    WrongAnswer(.en, "setas", "accepts division",
        "  while (tok('*')) e = ['*', e, atom()];",
        #"""
          let op;
          while ((op = tok(/[*\/]/))) e = [op, e, atom()];
        """#),
    WrongAnswer(.pt, "setas", "aceita menos unário",
        "function atomo(): Expr {",
        #"""
        function atomo(): Expr {
          if (tok('-')) return ['-', 0, atomo()];
        """#),
    WrongAnswer(.en, "setas", "accepts a unary minus",
        "function atom(): Expr {",
        #"""
        function atom(): Expr {
          if (tok('-')) return ['-', 0, atom()];
        """#),
    WrongAnswer(.pt, "setas", "aceita corpo entre chaves",
        "corpo: expr() };   /",
        "corpo: tok('{') ? (() => { const e = expr(); s.skipWs(); s.expect('}'); return e; })() : expr() };   // past"),
    WrongAnswer(.en, "setas", "accepts a body in braces",
        "body: expr() };   // past",
        "body: tok('{') ? (() => { const e = expr(); s.skipWs(); s.expect('}'); return e; })() : expr() };   // past"),

    // mini
    WrongAnswer(.pt, "mini", "tira o # até de dentro do texto",
        #"""
          const s = new Scanner(src);
          const out: Token[] = [];
        """#,
        #"""
          const s = new Scanner(src.replace(/#.*/g, (m) => ' '.repeat(m.length)));
          const out: Token[] = [];
        """#),
    WrongAnswer(.en, "mini", "removes # even inside a string",
        #"""
          const s = new Scanner(src);
          const out: Token[] = [];
        """#,
        #"""
          const s = new Scanner(src.replace(/#.*/g, (m) => ' '.repeat(m.length)));
          const out: Token[] = [];
        """#),
    WrongAnswer(.pt, "mini", "o texto não aceita quebra de linha",
        #"s.match(/[^"]*/)"#,
        #"s.match(/[^"\n]*/)"#),
    WrongAnswer(.en, "mini", "the string cannot hold a line break",
        #"s.match(/[^"]*/)"#,
        #"s.match(/[^"\n]*/)"#),
    WrongAnswer(.pt, "mini", "a barra vira escape no texto",
        #"      value = s.match(/[^"]*/);"#,
        #"      value = s.match(/[^"]*/)!.replace(/\\n/g, '\n').replace(/\\(.)/g, '$1');"#),
    WrongAnswer(.en, "mini", "the backslash escapes inside a string",
        #"      value = s.match(/[^"]*/);"#,
        #"      value = s.match(/[^"]*/)!.replace(/\\n/g, '\n').replace(/\\(.)/g, '$1');"#),
    WrongAnswer(.pt, "mini", "apara o texto",
        #"      value = s.match(/[^"]*/);"#,
        #"      value = s.match(/[^"]*/)!.trim();"#),
    WrongAnswer(.en, "mini", "trims the string",
        #"      value = s.match(/[^"]*/);"#,
        #"      value = s.match(/[^"]*/)!.trim();"#),
    WrongAnswer(.pt, "mini", "o let declara antes de ler a expressão",
        #"""
        amb.vars.set(i.nome, avalia(i.e, amb)); break;
              case 'set'
        """#,
        #"""
        amb.vars.set(i.nome, undefined); amb.vars.set(i.nome, avalia(i.e, amb)); break;
              case 'set'
        """#),
    WrongAnswer(.en, "mini", "let declares before reading the expression",
        #"""
        env.vars.set(i.name, evalExpr(i.e, env)); break;
              case 'set'
        """#,
        #"""
        env.vars.set(i.name, undefined); env.vars.set(i.name, evalExpr(i.e, env)); break;
              case 'set'
        """#),
    WrongAnswer(.pt, "mini", "o while exige booleano",
        "while (avalia(i.cond, amb)) executa",
        "while (avalia(i.cond, amb) === true) executa"),
    WrongAnswer(.en, "mini", "while wants a boolean",
        "while (evalExpr(i.cond, env)) exec",
        "while (evalExpr(i.cond, env) === true) exec"),
    WrongAnswer(.pt, "mini", "o ; é opcional antes de }",
        #"""
            ts.expect('op', ';');
            return { k: 'print', es };
        """#,
        #"""
            if (!ts.check('op', '}')) ts.expect('op', ';');
            return { k: 'print', es };
        """#),
    WrongAnswer(.en, "mini", "the ; is optional before }",
        #"""
            ts.expect('op', ';');
            return { k: 'print', es };
        """#,
        #"""
            if (!ts.check('op', '}')) ts.expect('op', ';');
            return { k: 'print', es };
        """#),
    WrongAnswer(.pt, "mini", "aceita comando vazio",
        "  ts.error('esperava uma instrução');",
        #"""
          if (ts.match('op', ';')) return { k: 'print', es: [] } as Instr;
          ts.error('esperava uma instrução');
        """#),
    WrongAnswer(.en, "mini", "accepts an empty statement",
        "  ts.error('expected a statement');",
        #"""
          if (ts.match('op', ';')) return { k: 'print', es: [] } as Stmt;
          ts.error('expected a statement');
        """#),
    WrongAnswer(.pt, "mini", "aceita comentário com //",
        "    if (s.match('#'))",
        #"    if (s.match(/#|\/\//))"#),
    WrongAnswer(.en, "mini", "accepts // comments",
        "    if (s.match('#'))",
        #"    if (s.match(/#|\/\//))"#),
    WrongAnswer(.pt, "mini", "aceita aspas simples",
        #"    } else if (s.match('"')) {"#,
        #"""
            } else if ((m = s.match(/'[^']*'/))) { type = 'str'; value = m.slice(1, -1);
            } else if (s.match('"')) {
        """#),
    WrongAnswer(.en, "mini", "accepts single quotes",
        #"    } else if (s.match('"')) {"#,
        #"""
            } else if ((m = s.match(/'[^']*'/))) { type = 'str'; value = m.slice(1, -1);
            } else if (s.match('"')) {
        """#),
    WrongAnswer(.pt, "mini", "aceita = dentro da expressão",
        "  if (t.type === 'ident') return { k: 'var'",
        #"""
          if (t.type === 'ident' && ts.match('op', '=')) return { k: 'un', op: '-', a: expr(0) };
          if (t.type === 'ident') return { k: 'var'
        """#),
    WrongAnswer(.en, "mini", "accepts = inside an expression",
        "  if (t.type === 'ident') return { k: 'var'",
        #"""
          if (t.type === 'ident' && ts.match('op', '=')) return { k: 'un', op: '-', a: expr(0) };
          if (t.type === 'ident') return { k: 'var'
        """#),
    WrongAnswer(.pt, "mini", "o número guarda o texto",
        "value = Number(m); }",
        "value = m.includes('.') ? (m as unknown as number) : Number(m); }"),
    WrongAnswer(.en, "mini", "the number keeps its text",
        "value = Number(m); }",
        "value = m.includes('.') ? (m as unknown as number) : Number(m); }"),
    WrongAnswer(.pt, "mini", "a condição do while enxerga o bloco",
        "        while (avalia(i.cond, amb)) executa([i.corpo], amb, saida);",
        "        { const inner: Ambiente = { vars: new Map(), pai: amb }; while (avalia(i.cond, inner)) executa(i.corpo.corpo, inner, saida); }"),
    WrongAnswer(.en, "mini", "the while condition sees the block",
        "        while (evalExpr(i.cond, env)) exec([i.body], env, output);",
        "        { const inner: Env = { vars: new Map(), parent: env }; while (evalExpr(i.cond, inner)) exec(i.body.body, inner, output); }"),

    // first-follow
    WrongAnswer(.pt, "first-follow", "uma passada por regra",
        "  while (passada());",
        "  for (const _ of regras) passada();"),
    WrongAnswer(.en, "first-follow", "one pass per rule",
        "  while (pass());",
        "  for (const _ of rules) pass();"),
]
