// Testes dos operadores. As expressões vêm do parser pronto, já encaixadas nas posições, e as
// linhas de Rows, um operador que entrega linhas guardadas na memória e conta como foi usado.

function layout(names: string[]): ColumnRef[] {
  return names.map(name => ({ table: 't', name }));
}

// Uma expressão sobre as colunas `names`, como o parser pronto a entrega: expr('a + 1', ['a', 'b']).
function expr(text: string, names: string[] = []): Expr {
  const statement = parse(`SELECT ${text} FROM t`);
  if (statement.kind !== 'select' || !statement.items) throw new Error('not an expression: ' + text);
  return bind(statement.items[0].expr, layout(names));
}

function source(names: string[], data: Row[]): Rows {
  return new Rows(layout(names), data);
}

// Toda linha que um operador entrega, do open() até o null, no máximo 1000.
function drain(op: Operator): Row[] {
  const out: Row[] = [];
  op.open();
  for (let row = op.next(); row && out.length < 1000; row = op.next()) out.push(row);
  op.close();
  return out;
}

test('evaluate lê literais e colunas', (t, P) => {
  const row: Row = [7, 'ana', null];
  const names = ['id', 'name', 'city'];
  t.expect("evaluate(name, [7, 'ana', NULL])", () => P.evaluate(expr('name', names), row), 'ana');
  t.expect("evaluate(id, [7, 'ana', NULL])", () => P.evaluate(expr('id', names), row), 7);
  t.expect("evaluate(city, [7, 'ana', NULL])", () => P.evaluate(expr('city', names), row), null);
  t.expect("evaluate('hi', [])", () => P.evaluate(expr("'hi'"), []), 'hi');
  t.expect('evaluate(2.5, [])', () => P.evaluate(expr('2.5'), []), 2.5);
  t.expect('evaluate(NULL, [])', () => P.evaluate(expr('NULL'), []), null);
});

test('Aritmética como o SQLite faz', (t, P) => {
  const ev = (text: string, row: Row = [5, null]) => P.evaluate(expr(text, ['a', 'b']), row);
  t.expect('2 + 3 * 4', () => ev('2 + 3 * 4'), 14);
  t.expect('7 / 2', () => ev('7 / 2'), 3);
  t.expect('-7 / 2', () => ev('-7 / 2'), -3);
  t.expect('7.5 / 2', () => ev('7.5 / 2'), 3.75);
  t.expect('7 / 2.5', () => ev('7 / 2.5'), 2.8);
  t.expect('1 / 0', () => ev('1 / 0'), null);
  t.expect('-a, a = 5', () => ev('-a'), -5);
  t.expect('a - b, a = 5, b = NULL', () => ev('a - b'), null);
  t.expect('a - 2, a = 5', () => ev('a - 2'), 3);
  t.expect('-b, b = NULL', () => ev('-b'), null);
  t.expect('a * 1.5, a = 5', () => ev('a * 1.5'), 7.5);
  t.expect('1.5 / 0', () => ev('1.5 / 0'), null);
  t.expect('6000000001 / 2', () => ev('6000000001 / 2'), 3000000000);
  t.expect('-a IS NULL, a = 0', () => ev('-a IS NULL', [0, null]), 0);
});

test('Uma comparação com NULL é desconhecida, IS NULL não', (t, P) => {
  const ev = (text: string, row: Row) => P.evaluate(expr(text, ['a', 'b']), row);
  t.expect('a = 1, a = 1', () => ev('a = 1', [1, null]), 1);
  t.expect('a = 2, a = 1', () => ev('a = 2', [1, null]), 0);
  t.expect('a <> 1, a = 1', () => ev('a <> 1', [1, null]), 0);
  t.expect('a <> 2, a = 1', () => ev('a <> 2', [1, null]), 1);
  t.expect('b = 1, b = NULL', () => ev('b = 1', [1, null]), null);
  t.expect('b = NULL, b = NULL', () => ev('b = NULL', [1, null]), null);
  t.expect('b <> 1, b = NULL', () => ev('b <> 1', [1, null]), null);
  t.expect('b IS NULL, b = NULL', () => ev('b IS NULL', [1, null]), 1);
  t.expect('a IS NULL, a = 1', () => ev('a IS NULL', [1, null]), 0);
  t.expect('b IS NOT NULL, b = NULL', () => ev('b IS NOT NULL', [1, null]), 0);
});

test('AND e OR com um lado desconhecido', (t, P) => {
  const values: Value[] = [1, 0, null];
  const table = (op: string) => values.map(a => values.map(b => P.evaluate(expr(`a ${op} b`, ['a', 'b']), [a, b])));
  // As linhas são a = 1, 0, NULL; as colunas são b = 1, 0, NULL.
  t.expect('a AND b, para a e b em 1, 0, NULL', () => table('AND'), [[1, 0, null], [0, 0, 0], [null, 0, null]]);
  t.expect('a OR b, para a e b em 1, 0, NULL', () => table('OR'), [[1, 1, 1], [1, 0, null], [1, null, null]]);
  t.expect('NOT a, para a em 1, 0, NULL', () => values.map(a => P.evaluate(expr('NOT a', ['a']), [a])), [0, 1, null]);
  t.expect('NOT 5', () => P.evaluate(expr('NOT 5'), []), 0);
  t.expect('2 AND 5', () => P.evaluate(expr('2 AND 5'), []), 1);
  t.expect('0 OR 5', () => P.evaluate(expr('0 OR 5'), []), 1);
});

test('Um texto é verdadeiro pelo número com que começa', (t, P) => {
  const names = ['id', 'note'];
  const data: Row[] = [[1, 'abc'], [2, '3 apples'], [3, ''], [4, '0'], [5, null]];
  t.expect("NOT 'abc'", () => P.evaluate(expr("NOT 'abc'"), []), 1);
  t.expect("NOT '3 apples'", () => P.evaluate(expr("NOT '3 apples'"), []), 0);
  t.expect("1 AND 'abc'", () => P.evaluate(expr("1 AND 'abc'"), []), 0);
  t.expect('linhas do Filter(note), como o truth() as julga', () => drain(new P.Filter(source(names, data), expr('note', names))), [[2, '3 apples']]);
});

test('Valores de tipos diferentes se comparam na ordem do formato do arquivo', (t, P) => {
  const ev = (text: string) => P.evaluate(expr(text), []);
  t.expect("1 < 'a'", () => ev("1 < 'a'"), 1);
  t.expect("'b' > 'a'", () => ev("'b' > 'a'"), 1);
  t.expect('10 > 9', () => ev('10 > 9'), 1);
  t.expect('9 < 9', () => ev('9 < 9'), 0);
  t.expect('9 > 9', () => ev('9 > 9'), 0);
  t.expect('9 <= 9', () => ev('9 <= 9'), 1);
  t.expect('10 <= 9', () => ev('10 <= 9'), 0);
  t.expect('8 <= 9', () => ev('8 <= 9'), 1);
  t.expect('9 >= 9', () => ev('9 >= 9'), 1);
  t.expect('8 >= 9', () => ev('8 >= 9'), 0);
  t.expect('10 >= 9', () => ev('10 >= 9'), 1);
  t.expect('10 <> 9', () => ev('10 <> 9'), 1);
  t.expect('9 <> 9', () => ev('9 <> 9'), 0);
  t.expect("'10' < '9'", () => ev("'10' < '9'"), 1);
  t.expect("'b' < 'a'", () => ev("'b' < 'a'"), 0);
  t.expect('2.5 = 2.5', () => ev('2.5 = 2.5'), 1);
  t.expect("2 = '2'", () => ev("2 = '2'"), 0);
  t.expect("'5' > 9", () => ev("'5' > 9"), 1);
  t.expect("'5' >= 9", () => ev("'5' >= 9"), 1);
  t.expect("'5' <= 9", () => ev("'5' <= 9"), 0);
  t.expect("'5' < 9", () => ev("'5' < 9"), 0);
  t.expect("2 <> '2'", () => ev("2 <> '2'"), 1);
  t.expect("'😀' > '\\uFFFD'", () => ev("'😀' > '\uFFFD'"), 1);
});

test('Filter fica só com as linhas cuja condição é verdadeira', (t, P) => {
  const names = ['id', 'score'];
  const rows = source(names, [[1, 9], [2, null], [3, 2], [4, 7], [5, 6]]);
  const filter = new P.Filter(rows, expr('score > 5', names));
  t.expect('filter.columns', () => filter.columns, layout(names));
  t.expect('linhas de Filter(score > 5)', () => drain(filter), [[1, 9], [4, 7], [5, 6]]);
  const either = new P.Filter(source(names, [[1, 9], [2, null], [3, 2]]), expr('score > 5 OR score IS NULL', names));
  t.expect('linhas de Filter(score > 5 OR score IS NULL)', () => drain(either), [[1, 9], [2, null]]);
});

test('Project calcula um valor por expressão', (t, P) => {
  const names = ['id', 'price'];
  const project = new P.Project(source(names, [[1, 10], [2, 2.5], [3, null]]), [expr('id', names), expr('price * 2', names), expr("'x'", names)], ['id', 'double', 'tag']);
  t.expect('nomes de project.columns', () => project.columns.map(c => c.name), ['id', 'double', 'tag']);
  t.expect('linhas de Project(id, price * 2, \'x\')', () => drain(project), [[1, 20, 'x'], [2, 5, 'x'], [3, null, 'x']]);
});

test('Sort ordena por todas as chaves, com NULL primeiro, e mantém os empates na ordem', (t, P) => {
  const names = ['team', 'score', 'tag'];
  const data: Row[] = [['b', 3, 'r1'], ['a', 5, 'r2'], [null, 1, 'r3'], ['a', 5, 'r4'], ['b', null, 'r5'], ['a', 9, 'r6']];
  const by = (text: string, desc: boolean) => ({ expr: expr(text, names), desc });
  t.expect('tags depois de ORDER BY team, score DESC',
    () => drain(new P.Sort(source(names, data), [by('team', false), by('score', true)])).map(r => r[2]), ['r3', 'r6', 'r2', 'r4', 'r1', 'r5']);
  t.expect('tags depois de ORDER BY score',
    () => drain(new P.Sort(source(names, data), [by('score', false)])).map(r => r[2]), ['r5', 'r3', 'r1', 'r2', 'r4', 'r6']);
  t.expect('tags depois de ORDER BY team DESC',
    () => drain(new P.Sort(source(names, data), [by('team', true)])).map(r => r[2]), ['r1', 'r5', 'r2', 'r4', 'r6', 'r3']);
});

test('Sort lê todas as linhas no open()', (t, P) => {
  const rows = source(['n'], [[3], [1], [2], [5], [4]]);
  const sort = new P.Sort(rows, [{ expr: expr('n', ['n']), desc: false }]);
  t.do('sort.open()', () => sort.open());
  t.expect('linhas puxadas do filho depois do open()', () => rows.pulls, 5);
  t.expect('sort.next()', () => sort.next(), [1]);
  t.expect('sort.next()', () => sort.next(), [2]);
  t.expect('linhas puxadas do filho, ainda', () => rows.pulls, 5);
});

test('Limit para de pedir linhas quando já tem o bastante', (t, P) => {
  const hundred = source(['n'], Array.from({ length: 100 }, (_, i) => [i + 1]));
  t.expect('linhas de Limit(3)', () => drain(new P.Limit(hundred, 3)), [[1], [2], [3]]);
  t.expect('linhas puxadas do filho', () => hundred.pulls, 3);
  const none = source(['n'], [[1], [2]]);
  t.expect('linhas de Limit(0)', () => drain(new P.Limit(none, 0)), []);
  t.expect('linhas puxadas do filho', () => none.pulls, 0);
  t.expect('linhas de Limit(5) sobre 2 linhas', () => drain(new P.Limit(source(['n'], [[1], [2]]), 5)), [[1], [2]]);
  const lazy = source(['n'], [[1], [2], [3]]);
  const two = new P.Limit(lazy, 2);
  t.do('open() de um Limit(2), e um next()', () => { two.open(); two.next(); });
  t.expect('linhas pedidas ao filho: uma por next()', () => lazy.pulls, 1);
});

test('open() recomeça do início', (t, P) => {
  const rows = source(['n'], [[3], [1], [2], [8]]);
  const n = expr('n', ['n']);
  const plan = new P.Limit(new P.Sort(new P.Filter(rows, expr('n > 1', ['n'])), [{ expr: n, desc: false }]), 2);
  t.expect('primeira vez', () => drain(plan), [[2], [3]]);
  t.expect('segunda vez', () => drain(plan), [[2], [3]]);
  t.expect('vezes que o filho foi aberto', () => rows.opens, 2);
});

test('close() chega ao filho', (t, P) => {
  const names = ['n'];
  const a = source(names, [[1], [2]]);
  const b = source(names, [[1], [2]]);
  t.do('esgotar Limit(Project(Filter(rows))) e fechar', () => {
    drain(new P.Limit(new P.Project(new P.Filter(a, expr('n > 0', names)), [expr('n', names)], ['n']), 1));
  });
  t.expect('vezes que as linhas foram fechadas', () => a.closes, 1);
  t.do('esgotar Sort(rows) e fechar', () => {
    drain(new P.Sort(b, [{ expr: expr('n', names), desc: false }]));
  });
  t.expect('vezes que as linhas foram fechadas', () => b.closes >= 1, true);
});

test('Num Filter, todo número menos o zero é verdadeiro, não só o 1', (t, P) => {
  const names = ['id', 'score'];
  const rows = source(names, [[1, 9], [2, 0], [3, null], [4, 1], [5, -2.5]]);
  t.expect('linhas de Filter(score)', () => drain(new P.Filter(rows, expr('score', names))), [[1, 9], [4, 1], [5, -2.5]]);
});

test('open() recomeça mesmo sem um close()', (t, P) => {
  const n = expr('n', ['n']);
  const sort = new P.Sort(source(['n'], [[3], [1], [2]]), [{ expr: n, desc: false }]);
  t.do('sort.open(), um next(), e nenhum close()', () => {
    sort.open();
    sort.next();
  });
  t.expect('linhas do mesmo Sort aberto de novo', () => drain(sort), [[1], [2], [3]]);
  const limit = new P.Limit(source(['n'], [[3], [1], [2]]), 2);
  t.do('limit.open(), um next(), e nenhum close()', () => {
    limit.open();
    limit.next();
  });
  t.expect('linhas do mesmo Limit(2) aberto de novo', () => drain(limit), [[3], [1]]);
});
