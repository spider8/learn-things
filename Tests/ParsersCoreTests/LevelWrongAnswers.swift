import LearnCore

/// Os erros de nível, em todos os exercícios: associar para o lado errado, separar em dois laços os
/// operadores do mesmo nível, dar ao menos unário mais (ou menos) do que ele leva, perder o parêntese de
/// dentro. Onde não há operador, o erro equivalente: a repetição que para cedo, a ordem trocada.
/// Quase metade passava antes de 29 de dezembro de 2026: `8/4*2` não aparecia em exercício nenhum.
let levelWrongAnswers: [WrongAnswer] = [
    // hora
    WrongAnswer(.pt, "hora", "aceita qualquer separador",
        "s.expect(':');",
        "s.next();"),
    WrongAnswer(.en, "hora", "accepts any separator",
        "s.expect(':');",
        "s.next();"),
    WrongAnswer(.pt, "hora", "lê a hora como um número só",
        #"""
        digito(); digito();
          s.expect(':');
        """#,
        #"""
        s.expect(/[0-9]+/, 'x');
          s.expect(':');
        """#),
    WrongAnswer(.en, "hora", "reads the hour as one number",
        #"""
        digit(); digit();
          s.expect(':');
        """#,
        #"""
        s.expect(/[0-9]+/, 'x');
          s.expect(':');
        """#),

    // literais
    WrongAnswer(.pt, "literais", "escolhe pela letra e não confere o resto",
        "s.expect('null');  return null;",
        "s.expect(/n[a-z]*/, 'null');  return null;"),
    WrongAnswer(.en, "literais", "picks by the letter and never checks the rest",
        "s.expect('null');  return null;",
        "s.expect(/n[a-z]*/, 'null');  return null;"),
    WrongAnswer(.pt, "literais", "aceita maiúsculas",
        "s.expect('true');  return true;",
        #"""
        s.expect('true');  return true;
            case 'T': s.expect('TRUE');  return true;
        """#),
    WrongAnswer(.en, "literais", "accepts capitals",
        "s.expect('true');  return true;",
        #"""
        s.expect('true');  return true;
            case 'T': s.expect('TRUE');  return true;
        """#),

    // binario
    WrongAnswer(.pt, "binario", "o primeiro bit vale menos",
        #"""
          let v = bit();
          while (s.check(/[01]/)) {
            v = v * 2 + bit();
          }
          return v;
        """#,
        #"""
          let v = bit(), peso = 1;
          while (s.check(/[01]/)) {
            peso = peso * 2;
            v = v + peso * bit();
          }
          return v;
        """#),
    WrongAnswer(.en, "binario", "the first bit is worth the least",
        #"""
          let v = bit();
          while (s.check(/[01]/)) {
            v = v * 2 + bit();
          }
          return v;
        """#,
        #"""
          let v = bit(), weight = 1;
          while (s.check(/[01]/)) {
            weight = weight * 2;
            v = v + weight * bit();
          }
          return v;
        """#),
    WrongAnswer(.pt, "binario", "a recursão soma os bits da direita",
        #"""
          let v = bit();
          while (s.check(/[01]/)) {
            v = v * 2 + bit();
          }
          return v;
        """#,
        #"""
          const v = bit();
          return s.check(/[01]/) ? v * 2 + binario() : v;
        """#),
    WrongAnswer(.en, "binario", "recursion adds the bits on the right",
        #"""
          let v = bit();
          while (s.check(/[01]/)) {
            v = v * 2 + bit();
          }
          return v;
        """#,
        #"""
          const v = bit();
          return s.check(/[01]/) ? v * 2 + binary() : v;
        """#),

    // numero
    WrongAnswer(.pt, "numero", "aceita vários sinais",
        "s.match('-'); ",
        "while (s.match('-')); "),
    WrongAnswer(.en, "numero", "accepts several signs",
        "s.match('-'); ",
        "while (s.match('-')); "),
    WrongAnswer(.pt, "numero", "uma casa decimal só",
        "if (s.match('.')) digitos();",
        "if (s.match('.')) s.expect(/[0-9]/, 'x');"),
    WrongAnswer(.en, "numero", "a single decimal place",
        "if (s.match('.')) digits();",
        "if (s.match('.')) s.expect(/[0-9]/, 'x');"),
    WrongAnswer(.pt, "numero", "a parte inteira é opcional",
        #"""
          inteiro();

        """#,
        #"""
          if (!s.check('.')) inteiro();

        """#),
    WrongAnswer(.en, "numero", "the integer part is optional",
        #"""
          integer();

        """#,
        #"""
          if (!s.check('.')) integer();

        """#),

    // parenteses
    WrongAnswer(.pt, "parenteses", "só o primeiro grupo de cada nível conta",
        "max = Math.max(max, grupo());",
        #"""
        const g = grupo();
            if (max === 0) max = g;
        """#),
    WrongAnswer(.en, "parenteses", "only the first group of each level counts",
        "max = Math.max(max, group());",
        #"""
        const g = group();
            if (max === 0) max = g;
        """#),

    // listas
    WrongAnswer(.pt, "listas", "a lista de dentro se desmancha na de fora",
        "if (s.check('[')) return lista();",
        "if (s.check('[')) { const v = lista(); return v.length === 1 ? v[0] : v; }"),
    WrongAnswer(.en, "listas", "the inner list dissolves into the outer one",
        "if (s.check('[')) return list();",
        "if (s.check('[')) { const v = list(); return v.length === 1 ? v[0] : v; }"),
    WrongAnswer(.pt, "listas", "um nível de lista dentro da outra",
        "    while (s.match(',')) itens.push(elemento());",
        "    if (s.match(',')) itens.push(elemento());"),
    WrongAnswer(.en, "listas", "one level of nesting only",
        "    while (s.match(',')) items.push(element());",
        "    if (s.match(',')) items.push(element());"),

    // comandos
    WrongAnswer(.pt, "comandos", "só o último argumento fica",
        "while (s.match(',')) args.push(inteiro());",
        "while (s.match(',')) args[0] = inteiro();"),
    WrongAnswer(.en, "comandos", "only the last argument is kept",
        "while (s.match(',')) args.push(integer());",
        "while (s.match(',')) args[0] = integer();"),
    WrongAnswer(.pt, "comandos", "lista de argumentos nunca é vazia",
        #"""
        if (!s.check(')')) {
              args.push
        """#,
        #"""
        if (true) {
              args.push
        """#),
    WrongAnswer(.en, "comandos", "the argument list is never empty",
        #"""
        if (!s.check(')')) {
              args.push
        """#,
        #"""
        if (true) {
              args.push
        """#),

    // subtracao
    WrongAnswer(.pt, "subtracao", "associa à direita",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const dir = num();
        """#,
        #"""
          if (s.check(/[-+]/)) {
            const op = s.next();
            const dir = expr();
        """#),
    WrongAnswer(.en, "subtracao", "right-associative",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const right = num();
        """#,
        #"""
          if (s.check(/[-+]/)) {
            const op = s.next();
            const right = expr();
        """#),
    WrongAnswer(.pt, "subtracao", "um laço para as somas e outro para as subtrações",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const dir = num();
            v = op === '+' ? v + dir : v - dir;
          }
        """#,
        #"""
          while (s.match('+')) v += num();
          while (s.match('-')) v -= num();
        """#),
    WrongAnswer(.en, "subtracao", "one loop for sums, another for subtractions",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const right = num();
            v = op === '+' ? v + right : v - right;
          }
        """#,
        #"""
          while (s.match('+')) v += num();
          while (s.match('-')) v -= num();
        """#),
    WrongAnswer(.pt, "subtracao", "um laço para as subtrações e outro para as somas",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const dir = num();
            v = op === '+' ? v + dir : v - dir;
          }
        """#,
        #"""
          while (s.match('-')) v -= num();
          while (s.match('+')) v += num();
        """#),
    WrongAnswer(.en, "subtracao", "one loop for subtractions, another for sums",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const right = num();
            v = op === '+' ? v + right : v - right;
          }
        """#,
        #"""
          while (s.match('-')) v -= num();
          while (s.match('+')) v += num();
        """#),
    WrongAnswer(.pt, "subtracao", "o + liga mais forte que o -",
        "const dir = num();",
        #"""
        let dir = num();
            if (op === '-') while (s.match('+')) dir += num();
        """#),
    WrongAnswer(.en, "subtracao", "+ binds tighter than -",
        "const right = num();",
        #"""
        let right = num();
            if (op === '-') while (s.match('+')) right += num();
        """#),

    // precedencia
    WrongAnswer(.pt, "precedencia", "um laço para o * e outro para o /",
        #"""
          let v = fator();
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = fator();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = fator();
          while (s.match('*')) v *= fator();
          while (s.match('/')) v /= fator();
        """#),
    WrongAnswer(.en, "precedencia", "one loop for *, another for /",
        #"""
          let v = factor();
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = factor();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = factor();
          while (s.match('*')) v *= factor();
          while (s.match('/')) v /= factor();
        """#),
    WrongAnswer(.pt, "precedencia", "um laço para o / e outro para o *",
        #"""
          let v = fator();
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = fator();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = fator();
          while (s.match('/')) v /= fator();
          while (s.match('*')) v *= fator();
        """#),
    WrongAnswer(.en, "precedencia", "one loop for /, another for *",
        #"""
          let v = factor();
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = factor();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = factor();
          while (s.match('/')) v /= factor();
          while (s.match('*')) v *= factor();
        """#),
    WrongAnswer(.pt, "precedencia", "um laço para o + e outro para o -",
        #"""
          let v = termo();
          while (s.check(/[-+]/)) {
            const op = s.next();
            const r = termo();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = termo();
          while (s.match('+')) v += termo();
          while (s.match('-')) v -= termo();
        """#),
    WrongAnswer(.en, "precedencia", "one loop for +, another for -",
        #"""
          let v = term();
          while (s.check(/[-+]/)) {
            const op = s.next();
            const r = term();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = term();
          while (s.match('+')) v += term();
          while (s.match('-')) v -= term();
        """#),
    WrongAnswer(.pt, "precedencia", "um laço para o - e outro para o +",
        #"""
          let v = termo();
          while (s.check(/[-+]/)) {
            const op = s.next();
            const r = termo();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = termo();
          while (s.match('-')) v -= termo();
          while (s.match('+')) v += termo();
        """#),
    WrongAnswer(.en, "precedencia", "one loop for -, another for +",
        #"""
          let v = term();
          while (s.check(/[-+]/)) {
            const op = s.next();
            const r = term();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = term();
          while (s.match('-')) v -= term();
          while (s.match('+')) v += term();
        """#),
    WrongAnswer(.pt, "precedencia", "o termo associa à direita",
        #"""
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = fator();
        """#,
        #"""
          if (s.check(/[*\/]/)) {
            const op = s.next();
            const r = termo();
        """#),
    WrongAnswer(.en, "precedencia", "the term is right-associative",
        #"""
          while (s.check(/[*\/]/)) {
            const op = s.next();
            const r = factor();
        """#,
        #"""
          if (s.check(/[*\/]/)) {
            const op = s.next();
            const r = term();
        """#),
    WrongAnswer(.pt, "precedencia", "a soma associa à direita",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const r = termo();
        """#,
        #"""
          if (s.check(/[-+]/)) {
            const op = s.next();
            const r = expr();
        """#),
    WrongAnswer(.en, "precedencia", "the sum is right-associative",
        #"""
          while (s.check(/[-+]/)) {
            const op = s.next();
            const r = term();
        """#,
        #"""
          if (s.check(/[-+]/)) {
            const op = s.next();
            const r = expr();
        """#),
    WrongAnswer(.pt, "precedencia", "o * liga mais forte que o /",
        "const r = fator();",
        #"""
        let r = fator();
            if (op === '/') while (s.match('*')) r *= fator();
        """#),
    WrongAnswer(.en, "precedencia", "* binds tighter than /",
        "const r = factor();",
        #"""
        let r = factor();
            if (op === '/') while (s.match('*')) r *= factor();
        """#),
    WrongAnswer(.pt, "precedencia", "o + liga mais forte que o -",
        "const r = termo();",
        #"""
        let r = termo();
            if (op === '-') while (s.match('+')) r += termo();
        """#),
    WrongAnswer(.en, "precedencia", "+ binds tighter than -",
        "const r = term();",
        #"""
        let r = term();
            if (op === '-') while (s.match('+')) r += term();
        """#),

    // potencia
    WrongAnswer(.pt, "potencia", "um laço para o * e outro para o /",
        #"""
          let v = unario(), op;
          while ((op = tok(/[*\/]/))) {
            const r = unario();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unario();
          while (tok('*')) v *= unario();
          while (tok('/')) v /= unario();
        """#),
    WrongAnswer(.en, "potencia", "one loop for *, another for /",
        #"""
          let v = unary(), op;
          while ((op = tok(/[*\/]/))) {
            const r = unary();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unary();
          while (tok('*')) v *= unary();
          while (tok('/')) v /= unary();
        """#),
    WrongAnswer(.pt, "potencia", "um laço para o + e outro para o -",
        #"""
          let v = termo(), op;
          while ((op = tok(/[-+]/))) {
            const r = termo();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = termo();
          while (tok('+')) v += termo();
          while (tok('-')) v -= termo();
        """#),
    WrongAnswer(.en, "potencia", "one loop for +, another for -",
        #"""
          let v = term(), op;
          while ((op = tok(/[-+]/))) {
            const r = term();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = term();
          while (tok('+')) v += term();
          while (tok('-')) v -= term();
        """#),
    WrongAnswer(.pt, "potencia", "o termo associa à direita",
        #"""
          while ((op = tok(/[*\/]/))) {
            const r = unario();
        """#,
        #"""
          if ((op = tok(/[*\/]/))) {
            const r = termo();
        """#),
    WrongAnswer(.en, "potencia", "the term is right-associative",
        #"""
          while ((op = tok(/[*\/]/))) {
            const r = unary();
        """#,
        #"""
          if ((op = tok(/[*\/]/))) {
            const r = term();
        """#),
    WrongAnswer(.pt, "potencia", "a soma associa à direita",
        #"""
          while ((op = tok(/[-+]/))) {
            const r = termo();
        """#,
        #"""
          if ((op = tok(/[-+]/))) {
            const r = expr();
        """#),
    WrongAnswer(.en, "potencia", "the sum is right-associative",
        #"""
          while ((op = tok(/[-+]/))) {
            const r = term();
        """#,
        #"""
          if ((op = tok(/[-+]/))) {
            const r = expr();
        """#),
    WrongAnswer(.pt, "potencia", "o menos unário leva a soma inteira",
        "if (tok('-')) return -unario();",
        "if (tok('-')) return -expr();"),
    WrongAnswer(.en, "potencia", "the unary minus takes the whole sum",
        "if (tok('-')) return -unary();",
        "if (tok('-')) return -expr();"),
    WrongAnswer(.pt, "potencia", "o menos do expoente não leva a potência",
        "return base ** unario();",
        "return base ** (tok('-') ? -primario() : unario());"),
    WrongAnswer(.en, "potencia", "the minus in the exponent leaves the power out",
        "return base ** unary();",
        "return base ** (tok('-') ? -primary() : unary());"),

    // posfixo
    WrongAnswer(.pt, "posfixo", "os prefixos saem na ordem trocada",
        #"""
          const op = s.match(/[-!]/);
          if (op) return { op, arg: unario() };
          return posfixo();
        """#,
        #"""
          const ops: string[] = [];
          for (let op; (op = s.match(/[-!]/)); ) ops.push(op);
          let no = posfixo();
          for (const op of ops) no = { op, arg: no };
          return no;
        """#),
    WrongAnswer(.en, "posfixo", "prefixes come out in reverse order",
        #"""
          const op = s.match(/[-!]/);
          if (op) return { op, arg: unary() };
          return postfix();
        """#,
        #"""
          const ops: string[] = [];
          for (let op; (op = s.match(/[-!]/)); ) ops.push(op);
          let node = postfix();
          for (const op of ops) node = { op, arg: node };
          return node;
        """#),
    WrongAnswer(.pt, "posfixo", "o parêntese não aceita outro dentro",
        #"""
          if (s.match('(')) {
            const e = expr();
        """#,
        #"""
          if (s.match('(')) {
            if (s.check('(')) s.error('x');
            const e = expr();
        """#),
    WrongAnswer(.en, "posfixo", "a parenthesis cannot hold another",
        #"""
          if (s.match('(')) {
            const e = expr();
        """#,
        #"""
          if (s.match('(')) {
            if (s.check('(')) s.error('x');
            const e = expr();
        """#),

    // pratt-nucleo
    WrongAnswer(.pt, "pratt-nucleo", "o * liga mais forte que o /",
        "'*': [20, 21], '/'",
        "'*': [22, 23], '/'"),
    WrongAnswer(.en, "pratt-nucleo", "* binds tighter than /",
        "'*': [20, 21], '/'",
        "'*': [22, 23], '/'"),
    WrongAnswer(.pt, "pratt-nucleo", "o - liga mais forte que o +",
        "'-': [10, 11]",
        "'-': [12, 13]"),
    WrongAnswer(.en, "pratt-nucleo", "- binds tighter than +",
        "'-': [10, 11]",
        "'-': [12, 13]"),
    WrongAnswer(.pt, "pratt-nucleo", "o + liga mais forte que o -",
        "'+': [10, 11]",
        "'+': [12, 13]"),
    WrongAnswer(.en, "pratt-nucleo", "+ binds tighter than -",
        "'+': [10, 11]",
        "'+': [12, 13]"),
    WrongAnswer(.pt, "pratt-nucleo", "um operador por chamada",
        "    left = led(op, left);  ",
        "    return led(op, left);  "),
    WrongAnswer(.en, "pratt-nucleo", "one operator per call",
        "    left = led(op, left);  ",
        "    return led(op, left);  "),
    WrongAnswer(.pt, "pratt-nucleo", "o lado direito recomeça do zero",
        "parseExpr(INFIX[op][1])",
        "parseExpr(0)"),
    WrongAnswer(.en, "pratt-nucleo", "the right side starts from zero",
        "parseExpr(INFIX[op][1])",
        "parseExpr(0)"),

    // pratt-direita
    WrongAnswer(.pt, "pratt-direita", "o * liga mais forte que o /",
        "'*': [20, 21], '/'",
        "'*': [22, 23], '/'"),
    WrongAnswer(.en, "pratt-direita", "* binds tighter than /",
        "'*': [20, 21], '/'",
        "'*': [22, 23], '/'"),
    WrongAnswer(.pt, "pratt-direita", "o + liga mais forte que o -",
        "'+': [10, 11]",
        "'+': [12, 13]"),
    WrongAnswer(.en, "pratt-direita", "+ binds tighter than -",
        "'+': [10, 11]",
        "'+': [12, 13]"),
    WrongAnswer(.pt, "pratt-direita", "o menos leva a multiplicação",
        "'-': 25, ",
        "'-': 20, "),
    WrongAnswer(.en, "pratt-direita", "the minus takes the multiplication",
        "'-': 25, ",
        "'-': 20, "),
    WrongAnswer(.pt, "pratt-direita", "o menos não leva a potência",
        "'-': 25, ",
        "'-': 35, "),
    WrongAnswer(.en, "pratt-direita", "the minus leaves the power out",
        "'-': 25, ",
        "'-': 35, "),

    // pratt-tabela
    WrongAnswer(.pt, "pratt-tabela", "o + liga mais forte que o -",
        "infix('+', 10, 11);",
        "infix('+', 12, 13);"),
    WrongAnswer(.en, "pratt-tabela", "+ binds tighter than -",
        "infix('+', 10, 11);",
        "infix('+', 12, 13);"),
    WrongAnswer(.pt, "pratt-tabela", "o * liga mais forte que o /",
        "infix('*', 20, 21);",
        "infix('*', 22, 23);"),
    WrongAnswer(.en, "pratt-tabela", "* binds tighter than /",
        "infix('*', 20, 21);",
        "infix('*', 22, 23);"),
    WrongAnswer(.pt, "pratt-tabela", "o - prefixo leva a multiplicação",
        "prefix('-', 25);",
        "prefix('-', 15);"),
    WrongAnswer(.en, "pratt-tabela", "the prefix - takes the multiplication",
        "prefix('-', 25);",
        "prefix('-', 15);"),
    WrongAnswer(.pt, "pratt-tabela", "o ! leva a multiplicação",
        "prefix('!', 25);",
        "prefix('!', 15);"),
    WrongAnswer(.en, "pratt-tabela", "! takes the multiplication",
        "prefix('!', 25);",
        "prefix('!', 15);"),
    WrongAnswer(.pt, "pratt-tabela", "o ! não leva a potência",
        "prefix('!', 25);",
        "prefix('!', 35);"),
    WrongAnswer(.en, "pratt-tabela", "! leaves the power out",
        "prefix('!', 25);",
        "prefix('!', 35);"),

    // pratt-led
    WrongAnswer(.pt, "pratt-led", "a soma associa à direita",
        "infix('-', 10, 11);",
        "infix('-', 11, 10);"),
    WrongAnswer(.en, "pratt-led", "the sum is right-associative",
        "infix('-', 10, 11);",
        "infix('-', 11, 10);"),
    WrongAnswer(.pt, "pratt-led", "o * liga mais forte que o /",
        "infix('*', 20, 21);",
        "infix('*', 22, 23);"),
    WrongAnswer(.en, "pratt-led", "* binds tighter than /",
        "infix('*', 20, 21);",
        "infix('*', 22, 23);"),
    WrongAnswer(.pt, "pratt-led", "a potência associa à esquerda",
        "infix('^', 31, 30);",
        "infix('^', 30, 31);"),
    WrongAnswer(.en, "pratt-led", "the power is left-associative",
        "infix('^', 31, 30);",
        "infix('^', 30, 31);"),
    WrongAnswer(.pt, "pratt-led", "o menos leva a multiplicação",
        "prefix('-', 25);",
        "prefix('-', 15);"),
    WrongAnswer(.en, "pratt-led", "the minus takes the multiplication",
        "prefix('-', 25);",
        "prefix('-', 15);"),
    WrongAnswer(.pt, "pratt-led", "o menos não leva a potência",
        "prefix('-', 25);",
        "prefix('-', 32);"),
    WrongAnswer(.en, "pratt-led", "the minus leaves the power out",
        "prefix('-', 25);",
        "prefix('-', 32);"),

    // pratt-ternario
    WrongAnswer(.pt, "pratt-ternario", "a subtração associa à direita",
        "infix('-', 10, 11);",
        "infix('-', 11, 10);"),
    WrongAnswer(.en, "pratt-ternario", "subtraction is right-associative",
        "infix('-', 10, 11);",
        "infix('-', 11, 10);"),
    WrongAnswer(.pt, "pratt-ternario", "o * liga mais forte que o /",
        "infix('*', 20, 21);",
        "infix('*', 22, 23);"),
    WrongAnswer(.en, "pratt-ternario", "* binds tighter than /",
        "infix('*', 20, 21);",
        "infix('*', 22, 23);"),
    WrongAnswer(.pt, "pratt-ternario", "o menos leva a soma",
        "prefix('-', 25);",
        "prefix('-', 9);"),
    WrongAnswer(.en, "pratt-ternario", "the minus takes the sum",
        "prefix('-', 25);",
        "prefix('-', 9);"),
    WrongAnswer(.pt, "pratt-ternario", "o menos leva a multiplicação",
        "prefix('-', 25);",
        "prefix('-', 15);"),
    WrongAnswer(.en, "pratt-ternario", "the minus takes the multiplication",
        "prefix('-', 25);",
        "prefix('-', 15);"),
    WrongAnswer(.pt, "pratt-ternario", "a atribuição associa à esquerda",
        "parseExpr(1));",
        "parseExpr(3));"),
    WrongAnswer(.en, "pratt-ternario", "assignment is left-associative",
        "parseExpr(1));",
        "parseExpr(3));"),

    // shunting
    WrongAnswer(.pt, "shunting", "um operador sai, e não todos",
        "while (operators.length > 0 && top().rbp > lbp) reduce();",
        "if (operators.length > 0 && top().rbp > lbp) reduce();"),
    WrongAnswer(.en, "shunting", "one operator leaves, not all of them",
        "while (operators.length > 0 && top().rbp > lbp) reduce();",
        "if (operators.length > 0 && top().rbp > lbp) reduce();"),
    WrongAnswer(.pt, "shunting", "o * liga mais forte que o /",
        "'*': [20, 21], '/'",
        "'*': [22, 23], '/'"),
    WrongAnswer(.en, "shunting", "* binds tighter than /",
        "'*': [20, 21], '/'",
        "'*': [22, 23], '/'"),
    WrongAnswer(.pt, "shunting", "o + liga mais forte que o -",
        "'+': [10, 11]",
        "'+': [12, 13]"),
    WrongAnswer(.en, "shunting", "+ binds tighter than -",
        "'+': [10, 11]",
        "'+': [12, 13]"),
    WrongAnswer(.pt, "shunting", "só o mesmo operador empata",
        "top().rbp > lbp) reduce();",
        "(top().rbp > rbp || (top().op === op && top().rbp > lbp))) reduce();"),
    WrongAnswer(.en, "shunting", "only the same operator ties",
        "top().rbp > lbp) reduce();",
        "(top().rbp > rbp || (top().op === op && top().rbp > lbp))) reduce();"),
    WrongAnswer(.pt, "shunting", "o ^ associa à esquerda",
        "'^': [31, 30]",
        "'^': [30, 31]"),
    WrongAnswer(.en, "shunting", "^ is left-associative",
        "'^': [31, 30]",
        "'^': [30, 31]"),

    // operadores
    WrongAnswer(.pt, "operadores", "o * liga mais forte que o /",
        "'*': 7, '/': 7",
        "'*': 8, '/': 7"),
    WrongAnswer(.en, "operadores", "* binds tighter than /",
        "'*': 7, '/': 7",
        "'*': 8, '/': 7"),
    WrongAnswer(.pt, "operadores", "o + liga mais forte que o -",
        "'+': 6, '-': 6",
        "'+': 7, '-': 6"),
    WrongAnswer(.en, "operadores", "+ binds tighter than -",
        "'+': 6, '-': 6",
        "'+': 7, '-': 6"),
    WrongAnswer(.pt, "operadores", "o != liga mais forte que o ==",
        "'!=': 4,",
        "'!=': 5,"),
    WrongAnswer(.en, "operadores", "!= binds tighter than ==",
        "'!=': 4,",
        "'!=': 5,"),
    WrongAnswer(.pt, "operadores", "o ! leva a soma",
        "return !parseExpr(8);",
        "return !parseExpr(6);"),
    WrongAnswer(.en, "operadores", "! takes the sum",
        "return !parseExpr(8);",
        "return !parseExpr(6);"),
    WrongAnswer(.pt, "operadores", "&& e || no mesmo nível",
        "'||': 2, '&&': 3",
        "'||': 3, '&&': 3"),
    WrongAnswer(.en, "operadores", "&& and || at the same level",
        "'||': 2, '&&': 3",
        "'||': 3, '&&': 3"),

    // calculadora
    WrongAnswer(.pt, "calculadora", "o termo associa à direita",
        #"""
          while ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = unario();
        """#,
        #"""
          if ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = termo();
        """#),
    WrongAnswer(.en, "calculadora", "the term is right-associative",
        #"""
          while ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = unary();
        """#,
        #"""
          if ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = term();
        """#),
    WrongAnswer(.pt, "calculadora", "um laço para o * e outro para o /",
        #"""
          let v = unario(), t;
          while ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = unario();
            v = t.value === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unario();
          while (ts.match('op', '*')) v *= unario();
          while (ts.match('op', '/')) v /= unario();
        """#),
    WrongAnswer(.en, "calculadora", "one loop for *, another for /",
        #"""
          let v = unary(), t;
          while ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = unary();
            v = t.value === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unary();
          while (ts.match('op', '*')) v *= unary();
          while (ts.match('op', '/')) v /= unary();
        """#),
    WrongAnswer(.pt, "calculadora", "um laço para o + e outro para o -",
        #"""
          let v = termo(), t;
          while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = termo();
            v = t.value === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = termo();
          while (ts.match('op', '+')) v += termo();
          while (ts.match('op', '-')) v -= termo();
        """#),
    WrongAnswer(.en, "calculadora", "one loop for +, another for -",
        #"""
          let v = term(), t;
          while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = term();
            v = t.value === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = term();
          while (ts.match('op', '+')) v += term();
          while (ts.match('op', '-')) v -= term();
        """#),
    WrongAnswer(.pt, "calculadora", "a soma associa à direita",
        #"""
          while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = termo();
        """#,
        #"""
          if ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = expr();
        """#),
    WrongAnswer(.en, "calculadora", "the sum is right-associative",
        #"""
          while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = term();
        """#,
        #"""
          if ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = expr();
        """#),
    WrongAnswer(.pt, "calculadora", "o menos unário leva a soma inteira",
        "if (ts.match('op', '-')) return -unario();",
        "if (ts.match('op', '-')) return -expr();"),
    WrongAnswer(.en, "calculadora", "the unary minus takes the whole sum",
        "if (ts.match('op', '-')) return -unary();",
        "if (ts.match('op', '-')) return -expr();"),
    WrongAnswer(.pt, "calculadora", "o parêntese não aceita outro dentro",
        #"""
          if (ts.match('op', '(')) {
            const v = expr();
        """#,
        #"""
          if (ts.match('op', '(')) {
            const v = termo();
            if (ts.check('op', '-')) return v - (ts.next(), termo()) + (ts.expect('op', ')'), 0);
        """#),
    WrongAnswer(.en, "calculadora", "a parenthesis cannot hold another",
        #"""
          if (ts.match('op', '(')) {
            const v = expr();
        """#,
        #"""
          if (ts.match('op', '(')) {
            const v = term();
            if (ts.check('op', '-')) return v - (ts.next(), term()) + (ts.expect('op', ')'), 0);
        """#),

    // json
    WrongAnswer(.pt, "json", "vírgula sobrando na lista",
        #"""
            do {
              arr.push(valor());
        """#,
        #"""
            do {
              s.skipWs();
              if (s.check(']')) break;
              arr.push(valor());
        """#),
    WrongAnswer(.en, "json", "trailing comma in an array",
        #"""
            do {
              arr.push(value());
        """#,
        #"""
            do {
              s.skipWs();
              if (s.check(']')) break;
              arr.push(value());
        """#),
    WrongAnswer(.pt, "json", "só objeto ou lista na raiz",
        #"""
          const v = valor();
          s.skipWs();
        """#,
        #"""
          s.skipWs();
          if (!s.check(/[{\[]/)) s.error('x');
          const v = valor();
          s.skipWs();
        """#),
    WrongAnswer(.en, "json", "only an object or array at the root",
        #"""
          const v = value();
          s.skipWs();
        """#,
        #"""
          s.skipWs();
          if (!s.check(/[{\[]/)) s.error('x');
          const v = value();
          s.skipWs();
        """#),

    // sql
    WrongAnswer(.pt, "sql", "AND e OR no mesmo nível",
        "  while (ts.match('kw', 'AND')) left = { op: 'AND', left, right: neg() };",
        "  for (let t; (t = ts.match('kw', 'AND') || ts.match('kw', 'OR')); ) left = { op: t.value, left, right: neg() };"),
    WrongAnswer(.en, "sql", "AND and OR at the same level",
        "  while (ts.match('kw', 'AND')) left = { op: 'AND', left, right: neg() };",
        "  for (let t; (t = ts.match('kw', 'AND') || ts.match('kw', 'OR')); ) left = { op: t.value, left, right: neg() };"),
    WrongAnswer(.pt, "sql", "AND associa à direita",
        "while (ts.match('kw', 'AND')) left = { op: 'AND', left, right: neg() };",
        "if (ts.match('kw', 'AND')) left = { op: 'AND', left, right: conj() };"),
    WrongAnswer(.en, "sql", "AND is right-associative",
        "while (ts.match('kw', 'AND')) left = { op: 'AND', left, right: neg() };",
        "if (ts.match('kw', 'AND')) left = { op: 'AND', left, right: conj() };"),
    WrongAnswer(.pt, "sql", "OR associa à direita",
        "while (ts.match('kw', 'OR')) left = { op: 'OR', left, right: conj() };",
        "if (ts.match('kw', 'OR')) left = { op: 'OR', left, right: cond() };"),
    WrongAnswer(.en, "sql", "OR is right-associative",
        "while (ts.match('kw', 'OR')) left = { op: 'OR', left, right: conj() };",
        "if (ts.match('kw', 'OR')) left = { op: 'OR', left, right: cond() };"),
    WrongAnswer(.pt, "sql", "OR liga mais forte que AND quando vem depois",
        "while (ts.match('kw', 'AND')) left = { op: 'AND', left, right: neg() };",
        "if (ts.match('kw', 'AND')) left = { op: 'AND', left, right: cond() };"),
    WrongAnswer(.en, "sql", "OR binds tighter when it comes after AND",
        "while (ts.match('kw', 'AND')) left = { op: 'AND', left, right: neg() };",
        "if (ts.match('kw', 'AND')) left = { op: 'AND', left, right: cond() };"),
    WrongAnswer(.pt, "sql", "NOT leva a condição inteira",
        "expr: neg() };",
        "expr: conj() };"),
    WrongAnswer(.en, "sql", "NOT takes the whole condition",
        "expr: neg() };",
        "expr: conj() };"),
    WrongAnswer(.pt, "sql", "o parêntese não aceita outro dentro",
        #"""
          if (ts.match('op', '(')) {
            const c = cond();
        """#,
        #"""
          if (ts.match('op', '(')) {
            if (ts.check('op', '(')) ts.error('x');
            const c = cond();
        """#),
    WrongAnswer(.en, "sql", "a parenthesis cannot hold another",
        #"""
          if (ts.match('op', '(')) {
            const c = cond();
        """#,
        #"""
          if (ts.match('op', '(')) {
            if (ts.check('op', '(')) ts.error('x');
            const c = cond();
        """#),

    // regex
    WrongAnswer(.pt, "regex", "o quantificador não vale sobre outro",
        "return quant ? { rep: a, quant } : a;",
        #"""
        if (quant && 'rep' in a) s.error('x');
          return quant ? { rep: a, quant } : a;
        """#),
    WrongAnswer(.en, "regex", "a quantifier cannot apply to another",
        "return quant ? { rep: a, quant } : a;",
        #"""
        if (quant && 'rep' in a) s.error('x');
          return quant ? { rep: a, quant } : a;
        """#),
    WrongAnswer(.pt, "regex", "a alternativa associa à direita",
        "while (s.match('|')) opcoes.push(concat());",
        "if (s.match('|')) opcoes.push(alt());"),
    WrongAnswer(.en, "regex", "alternation is right-associative",
        "while (s.match('|')) options.push(concat());",
        "if (s.match('|')) options.push(alt());"),

    // setas
    WrongAnswer(.pt, "setas", "a multiplicação associa à direita",
        "while (tok('*')) e = ['*', e, atomo()];",
        "if (tok('*')) e = ['*', e, produto()];"),
    WrongAnswer(.en, "setas", "multiplication is right-associative",
        "while (tok('*')) e = ['*', e, atom()];",
        "if (tok('*')) e = ['*', e, product()];"),
    WrongAnswer(.pt, "setas", "um laço para o + e outro para o -",
        "while ((op = tok(/[-+]/))) e = [op, e, produto()];",
        #"""
        while (tok('+')) e = ['+', e, produto()];
          while (tok('-')) e = ['-', e, produto()];
        """#),
    WrongAnswer(.en, "setas", "one loop for +, another for -",
        "while ((op = tok(/[-+]/))) e = [op, e, product()];",
        #"""
        while (tok('+')) e = ['+', e, product()];
          while (tok('-')) e = ['-', e, product()];
        """#),
    WrongAnswer(.pt, "setas", "um laço para o - e outro para o +",
        "while ((op = tok(/[-+]/))) e = [op, e, produto()];",
        #"""
        while (tok('-')) e = ['-', e, produto()];
          while (tok('+')) e = ['+', e, produto()];
        """#),
    WrongAnswer(.en, "setas", "one loop for -, another for +",
        "while ((op = tok(/[-+]/))) e = [op, e, product()];",
        #"""
        while (tok('-')) e = ['-', e, product()];
          while (tok('+')) e = ['+', e, product()];
        """#),

    // potencia
    WrongAnswer(.pt, "potencia", "um laço para o / e outro para o *",
        #"""
          let v = unario(), op;
          while ((op = tok(/[*\/]/))) {
            const r = unario();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unario();
          while (tok('/')) v /= unario();
          while (tok('*')) v *= unario();
        """#),
    WrongAnswer(.en, "potencia", "one loop for /, another for *",
        #"""
          let v = unary(), op;
          while ((op = tok(/[*\/]/))) {
            const r = unary();
            v = op === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unary();
          while (tok('/')) v /= unary();
          while (tok('*')) v *= unary();
        """#),
    WrongAnswer(.pt, "potencia", "um laço para o - e outro para o +",
        #"""
          let v = termo(), op;
          while ((op = tok(/[-+]/))) {
            const r = termo();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = termo();
          while (tok('-')) v -= termo();
          while (tok('+')) v += termo();
        """#),
    WrongAnswer(.en, "potencia", "one loop for -, another for +",
        #"""
          let v = term(), op;
          while ((op = tok(/[-+]/))) {
            const r = term();
            v = op === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = term();
          while (tok('-')) v -= term();
          while (tok('+')) v += term();
        """#),

    // calculadora
    WrongAnswer(.pt, "calculadora", "um laço para o / e outro para o *",
        #"""
          let v = unario(), t;
          while ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = unario();
            v = t.value === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unario();
          while (ts.match('op', '/')) v /= unario();
          while (ts.match('op', '*')) v *= unario();
        """#),
    WrongAnswer(.en, "calculadora", "one loop for /, another for *",
        #"""
          let v = unary(), t;
          while ((t = ts.match('op', '*') || ts.match('op', '/'))) {
            const r = unary();
            v = t.value === '*' ? v * r : v / r;
          }
        """#,
        #"""
          let v = unary();
          while (ts.match('op', '/')) v /= unary();
          while (ts.match('op', '*')) v *= unary();
        """#),
    WrongAnswer(.pt, "calculadora", "um laço para o - e outro para o +",
        #"""
          let v = termo(), t;
          while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = termo();
            v = t.value === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = termo();
          while (ts.match('op', '-')) v -= termo();
          while (ts.match('op', '+')) v += termo();
        """#),
    WrongAnswer(.en, "calculadora", "one loop for -, another for +",
        #"""
          let v = term(), t;
          while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
            const r = term();
            v = t.value === '+' ? v + r : v - r;
          }
        """#,
        #"""
          let v = term();
          while (ts.match('op', '-')) v -= term();
          while (ts.match('op', '+')) v += term();
        """#),

    // setas
    WrongAnswer(.pt, "setas", "a soma associa à direita",
        "while ((op = tok(/[-+]/))) e = [op, e, produto()];",
        "if ((op = tok(/[-+]/))) e = [op, e, soma()];"),
    WrongAnswer(.en, "setas", "the sum is right-associative",
        "while ((op = tok(/[-+]/))) e = [op, e, product()];",
        "if ((op = tok(/[-+]/))) e = [op, e, sum()];"),

    // mini
    WrongAnswer(.pt, "mini", "o * liga mais forte que o /",
        "'*': 6, '/': 6",
        "'*': 7, '/': 6"),
    WrongAnswer(.en, "mini", "* binds tighter than /",
        "'*': 6, '/': 6",
        "'*': 7, '/': 6"),
    WrongAnswer(.pt, "mini", "o + liga mais forte que o -",
        "'+': 5, '-': 5",
        "'+': 6, '-': 5"),
    WrongAnswer(.en, "mini", "+ binds tighter than -",
        "'+': 5, '-': 5",
        "'+': 6, '-': 5"),
    WrongAnswer(.pt, "mini", "o ! leva a soma",
        "a: expr(7) };",
        "a: expr(t.value === '!' ? 5 : 7) };"),
    WrongAnswer(.en, "mini", "! takes the sum",
        "a: expr(7) };",
        "a: expr(t.value === '!' ? 5 : 7) };"),
    WrongAnswer(.pt, "mini", "o != liga mais forte que o ==",
        "'!=': 3,",
        "'!=': 4,"),
    WrongAnswer(.en, "mini", "!= binds tighter than ==",
        "'!=': 3,",
        "'!=': 4,"),

    // panico
    WrongAnswer(.pt, "panico", "para no primeiro erro",
        "      sincroniza();",
        "      return r;"),
    WrongAnswer(.en, "panico", "stops at the first error",
        "      sync();",
        "      return r;"),

    // lexer-maximo
    WrongAnswer(.pt, "lexer-maximo", "o ponto sozinho conta como número",
        "s.pos = marca.fim;",
        "if (marca.tipo !== 'NUM') s.pos = marca.fim;"),
    WrongAnswer(.en, "lexer-maximo", "a lone dot counts as part of the number",
        "s.pos = mark.end;",
        "if (mark.type !== 'NUM') s.pos = mark.end;"),
    WrongAnswer(.pt, "lexer-maximo", "a marca é a primeira, e não a última",
        "if (aceita[estado]) marca",
        "if (aceita[estado] && !marca) marca"),
    WrongAnswer(.en, "lexer-maximo", "the mark is the first, not the last",
        "if (accepts[state]) mark",
        "if (accepts[state] && !mark) mark"),

    // first-follow
    WrongAnswer(.pt, "first-follow", "olha só a primeira vez em que o símbolo aparece",
        "rhs.slice(i + 1)",
        "rhs.slice(rhs.indexOf(rhs[i]) + 1)"),
    WrongAnswer(.en, "first-follow", "looks only at the first time the symbol appears",
        "rhs.slice(i + 1)",
        "rhs.slice(rhs.indexOf(rhs[i]) + 1)"),
    WrongAnswer(.pt, "first-follow", "o FOLLOW olha só o símbolo vizinho",
        "rhs.slice(i + 1)",
        "rhs.slice(i + 1, i + 2)"),
    WrongAnswer(.en, "first-follow", "FOLLOW looks only at the next symbol",
        "rhs.slice(i + 1)",
        "rhs.slice(i + 1, i + 2)"),

    // ll1-laco
    WrongAnswer(.pt, "ll1-laco", "não confere o terminal do topo",
        "if (topo !== ts.peek().type) ts.error('esperava ' + topo);",
        ""),
    WrongAnswer(.en, "ll1-laco", "never checks the terminal on top",
        "if (top !== ts.peek().type) ts.error('expected ' + top);",
        ""),
    WrongAnswer(.pt, "ll1-laco", "não empilha a marca do fim",
        "pilha = ['$', 'E'];",
        "pilha = ['E'];"),
    WrongAnswer(.en, "ll1-laco", "never pushes the end marker",
        "stack = ['$', 'E'];",
        "stack = ['E'];"),

    // lr-fecho
    WrongAnswer(.pt, "lr-fecho", "o fecho perde os itens que chegaram",
        #"""
        return estado;
        }

        // O
        """#,
        #"""
        return estado.slice(itens.length);
        }

        // O
        """#),
    WrongAnswer(.en, "lr-fecho", "the closure loses the items that arrived",
        #"""
        return state;
        }

        // The
        """#,
        #"""
        return state.slice(items.length);
        }

        // The
        """#),
    WrongAnswer(.pt, "lr-fecho", "o ponto não anda",
        "ponto: i.ponto + 1",
        "ponto: i.ponto"),
    WrongAnswer(.en, "lr-fecho", "the dot does not move",
        "dot: i.dot + 1",
        "dot: i.dot"),

    // lr-laco
    WrongAnswer(.pt, "lr-laco", "os operandos saem trocados",
        "valores.splice(valores.length - tamanho)",
        "valores.splice(valores.length - tamanho).reverse()"),
    WrongAnswer(.en, "lr-laco", "the operands come out swapped",
        "values.splice(values.length - length)",
        "values.splice(values.length - length).reverse()"),
    WrongAnswer(.pt, "lr-laco", "tira um estado só",
        "estados.length -= tamanho; ",
        "estados.length -= 1; "),
    WrongAnswer(.en, "lr-laco", "pops a single state",
        "states.length -= length; ",
        "states.length -= 1; "),

    // packrat
    WrongAnswer(.pt, "packrat", "a memória vale só para a expressão",
        "memo.set(chave, resposta);",
        "if (regra.nome === 'expr') memo.set(chave, resposta);"),
    WrongAnswer(.en, "packrat", "the memory only serves the expression",
        "memo.set(key, result);",
        "if (rule.name === 'expr') memo.set(key, result);"),
    WrongAnswer(.pt, "packrat", "a memória se apaga a cada chamada de fora",
        "const chave",
        #"""
        if (pos === 0) memo.clear();
          const chave
        """#),
    WrongAnswer(.en, "packrat", "the memory is wiped at position zero",
        "const key",
        #"""
        if (pos === 0) memo.clear();
          const key
        """#),

    // earley
    WrongAnswer(.pt, "earley", "não prevê a partir do que completou",
        "if (regras[prox]) { ",
        "if (regras[prox] && item.ponto === 0) { "),
    WrongAnswer(.en, "earley", "never predicts from what was completed",
        "if (rules[next]) { ",
        "if (rules[next] && item.dot === 0) { "),
    WrongAnswer(.pt, "earley", "origem trocada ao ler",
        "{ ...item, ponto: item.ponto + 1 }",
        "{ ...item, ponto: item.ponto + 1, origem: k }"),
    WrongAnswer(.en, "earley", "the origin changes on scan",
        "{ ...item, dot: item.dot + 1 }",
        "{ ...item, dot: item.dot + 1, origin: k }"),
]
