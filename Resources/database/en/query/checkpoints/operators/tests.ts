// Operator tests. The expressions come from the ready parser, already bound to positions, and the
// rows from Rows, an operator that hands out rows kept in memory and counts how it was used.

function layout(names: string[]): ColumnRef[] {
  return names.map(name => ({ table: 't', name }));
}

// An expression over the columns `names`, as the ready parser gives it: expr('a + 1', ['a', 'b']).
function expr(text: string, names: string[] = []): Expr {
  const statement = parse(`SELECT ${text} FROM t`);
  if (statement.kind !== 'select' || !statement.items) throw new Error('not an expression: ' + text);
  return bind(statement.items[0].expr, layout(names));
}

function source(names: string[], data: Row[]): Rows {
  return new Rows(layout(names), data);
}

// Every row an operator hands out, from open() to the null, at most 1000.
function drain(op: Operator): Row[] {
  const out: Row[] = [];
  op.open();
  for (let row = op.next(); row && out.length < 1000; row = op.next()) out.push(row);
  op.close();
  return out;
}

test('evaluate reads literals and columns', (t, P) => {
  const row: Row = [7, 'ana', null];
  const names = ['id', 'name', 'city'];
  t.expect("evaluate(name, [7, 'ana', NULL])", () => P.evaluate(expr('name', names), row), 'ana');
  t.expect("evaluate(id, [7, 'ana', NULL])", () => P.evaluate(expr('id', names), row), 7);
  t.expect("evaluate(city, [7, 'ana', NULL])", () => P.evaluate(expr('city', names), row), null);
  t.expect("evaluate('hi', [])", () => P.evaluate(expr("'hi'"), []), 'hi');
  t.expect('evaluate(2.5, [])', () => P.evaluate(expr('2.5'), []), 2.5);
  t.expect('evaluate(NULL, [])', () => P.evaluate(expr('NULL'), []), null);
});

test('Arithmetic as SQLite does it', (t, P) => {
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

test('A comparison with NULL is unknown, IS NULL is not', (t, P) => {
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

test('AND and OR with an unknown side', (t, P) => {
  const values: Value[] = [1, 0, null];
  const table = (op: string) => values.map(a => values.map(b => P.evaluate(expr(`a ${op} b`, ['a', 'b']), [a, b])));
  // Rows are a = 1, 0, NULL; columns are b = 1, 0, NULL.
  t.expect('a AND b, for a and b in 1, 0, NULL', () => table('AND'), [[1, 0, null], [0, 0, 0], [null, 0, null]]);
  t.expect('a OR b, for a and b in 1, 0, NULL', () => table('OR'), [[1, 1, 1], [1, 0, null], [1, null, null]]);
  t.expect('NOT a, for a in 1, 0, NULL', () => values.map(a => P.evaluate(expr('NOT a', ['a']), [a])), [0, 1, null]);
  t.expect('NOT 5', () => P.evaluate(expr('NOT 5'), []), 0);
  t.expect('2 AND 5', () => P.evaluate(expr('2 AND 5'), []), 1);
  t.expect('0 OR 5', () => P.evaluate(expr('0 OR 5'), []), 1);
});

test('A text is true by the number it starts with', (t, P) => {
  const names = ['id', 'note'];
  const data: Row[] = [[1, 'abc'], [2, '3 apples'], [3, ''], [4, '0'], [5, null]];
  t.expect("NOT 'abc'", () => P.evaluate(expr("NOT 'abc'"), []), 1);
  t.expect("NOT '3 apples'", () => P.evaluate(expr("NOT '3 apples'"), []), 0);
  t.expect("1 AND 'abc'", () => P.evaluate(expr("1 AND 'abc'"), []), 0);
  t.expect('rows of Filter(note), as truth() judges them', () => drain(new P.Filter(source(names, data), expr('note', names))), [[2, '3 apples']]);
});

test('Values of different types compare in the order of the file format', (t, P) => {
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

test('Filter keeps only the rows whose condition is true', (t, P) => {
  const names = ['id', 'score'];
  const rows = source(names, [[1, 9], [2, null], [3, 2], [4, 7], [5, 6]]);
  const filter = new P.Filter(rows, expr('score > 5', names));
  t.expect('filter.columns', () => filter.columns, layout(names));
  t.expect('rows of Filter(score > 5)', () => drain(filter), [[1, 9], [4, 7], [5, 6]]);
  const either = new P.Filter(source(names, [[1, 9], [2, null], [3, 2]]), expr('score > 5 OR score IS NULL', names));
  t.expect('rows of Filter(score > 5 OR score IS NULL)', () => drain(either), [[1, 9], [2, null]]);
});

test('Project computes one value per expression', (t, P) => {
  const names = ['id', 'price'];
  const project = new P.Project(source(names, [[1, 10], [2, 2.5], [3, null]]), [expr('id', names), expr('price * 2', names), expr("'x'", names)], ['id', 'double', 'tag']);
  t.expect('names of project.columns', () => project.columns.map(c => c.name), ['id', 'double', 'tag']);
  t.expect('rows of Project(id, price * 2, \'x\')', () => drain(project), [[1, 20, 'x'], [2, 5, 'x'], [3, null, 'x']]);
});

test('Sort orders by every key, with NULL first, and keeps ties in order', (t, P) => {
  const names = ['team', 'score', 'tag'];
  const data: Row[] = [['b', 3, 'r1'], ['a', 5, 'r2'], [null, 1, 'r3'], ['a', 5, 'r4'], ['b', null, 'r5'], ['a', 9, 'r6']];
  const by = (text: string, desc: boolean) => ({ expr: expr(text, names), desc });
  t.expect('tags after ORDER BY team, score DESC',
    () => drain(new P.Sort(source(names, data), [by('team', false), by('score', true)])).map(r => r[2]), ['r3', 'r6', 'r2', 'r4', 'r1', 'r5']);
  t.expect('tags after ORDER BY score',
    () => drain(new P.Sort(source(names, data), [by('score', false)])).map(r => r[2]), ['r5', 'r3', 'r1', 'r2', 'r4', 'r6']);
  t.expect('tags after ORDER BY team DESC',
    () => drain(new P.Sort(source(names, data), [by('team', true)])).map(r => r[2]), ['r1', 'r5', 'r2', 'r4', 'r6', 'r3']);
});

test('Sort reads every row in open()', (t, P) => {
  const rows = source(['n'], [[3], [1], [2], [5], [4]]);
  const sort = new P.Sort(rows, [{ expr: expr('n', ['n']), desc: false }]);
  t.do('sort.open()', () => sort.open());
  t.expect('rows pulled from the child after open()', () => rows.pulls, 5);
  t.expect('sort.next()', () => sort.next(), [1]);
  t.expect('sort.next()', () => sort.next(), [2]);
  t.expect('rows pulled from the child, still', () => rows.pulls, 5);
});

test('Limit stops asking for rows once it has enough', (t, P) => {
  const hundred = source(['n'], Array.from({ length: 100 }, (_, i) => [i + 1]));
  t.expect('rows of Limit(3)', () => drain(new P.Limit(hundred, 3)), [[1], [2], [3]]);
  t.expect('rows pulled from the child', () => hundred.pulls, 3);
  const none = source(['n'], [[1], [2]]);
  t.expect('rows of Limit(0)', () => drain(new P.Limit(none, 0)), []);
  t.expect('rows pulled from the child', () => none.pulls, 0);
  t.expect('rows of Limit(5) over 2 rows', () => drain(new P.Limit(source(['n'], [[1], [2]]), 5)), [[1], [2]]);
  const lazy = source(['n'], [[1], [2], [3]]);
  const two = new P.Limit(lazy, 2);
  t.do('open() of a Limit(2), and one next()', () => { two.open(); two.next(); });
  t.expect('rows pulled from the child: one for each next()', () => lazy.pulls, 1);
});

test('open() starts again from the beginning', (t, P) => {
  const rows = source(['n'], [[3], [1], [2], [8]]);
  const n = expr('n', ['n']);
  const plan = new P.Limit(new P.Sort(new P.Filter(rows, expr('n > 1', ['n'])), [{ expr: n, desc: false }]), 2);
  t.expect('first time', () => drain(plan), [[2], [3]]);
  t.expect('second time', () => drain(plan), [[2], [3]]);
  t.expect('times the child was opened', () => rows.opens, 2);
});

test('close() reaches the child', (t, P) => {
  const names = ['n'];
  const a = source(names, [[1], [2]]);
  const b = source(names, [[1], [2]]);
  t.do('drain Limit(Project(Filter(rows))) and close it', () => {
    drain(new P.Limit(new P.Project(new P.Filter(a, expr('n > 0', names)), [expr('n', names)], ['n']), 1));
  });
  t.expect('times the rows were closed', () => a.closes, 1);
  t.do('drain Sort(rows) and close it', () => {
    drain(new P.Sort(b, [{ expr: expr('n', names), desc: false }]));
  });
  t.expect('times the rows were closed', () => b.closes >= 1, true);
});

test('Any number but zero is true in a Filter, not only 1', (t, P) => {
  const names = ['id', 'score'];
  const rows = source(names, [[1, 9], [2, 0], [3, null], [4, 1], [5, -2.5]]);
  t.expect('rows of Filter(score)', () => drain(new P.Filter(rows, expr('score', names))), [[1, 9], [4, 1], [5, -2.5]]);
});

test('open() starts again even without a close()', (t, P) => {
  const n = expr('n', ['n']);
  const sort = new P.Sort(source(['n'], [[3], [1], [2]]), [{ expr: n, desc: false }]);
  t.do('sort.open(), one next(), and no close()', () => {
    sort.open();
    sort.next();
  });
  t.expect('rows of the same Sort opened again', () => drain(sort), [[1], [2], [3]]);
  const limit = new P.Limit(source(['n'], [[3], [1], [2]]), 2);
  t.do('limit.open(), one next(), and no close()', () => {
    limit.open();
    limit.next();
  });
  t.expect('rows of the same Limit(2) opened again', () => drain(limit), [[3], [1]]);
});
