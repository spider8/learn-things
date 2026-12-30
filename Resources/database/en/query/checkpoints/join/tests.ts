// Join and grouping tests. Both sides of a join are Rows, which count how often they were opened
// and how many rows left them, and the expressions come from the ready parser.

function layout(table: string, names: string[]): ColumnRef[] {
  return names.map(name => ({ table, name }));
}

// An expression over the columns of `refs`: 'p.id = o.person' over people then orders.
function expr(text: string, refs: ColumnRef[]): Expr {
  const statement = parse(`SELECT ${text} FROM t`);
  if (statement.kind !== 'select' || !statement.items) throw new Error('not an expression: ' + text);
  return bind(statement.items[0].expr, refs);
}

function drain(op: Operator): Row[] {
  const out: Row[] = [];
  op.open();
  for (let row = op.next(); row && out.length < 1000; row = op.next()) out.push(row);
  op.close();
  return out;
}

// People [id, name] and orders [id, person, total]. Person 2 has two orders, person 3 none, and
// order 13 belongs to nobody.
function people(): Rows {
  return new Rows(layout('p', ['id', 'name']), [[1, 'ana'], [2, 'bia'], [3, 'caio'], [null, 'dora']]);
}

function orders(): Rows {
  return new Rows(layout('o', ['id', 'person', 'total']), [[10, 2, 50], [11, 1, 20], [12, 2, 5], [13, null, 99], [14, 9, 1]]);
}

const both = [...layout('p', ['id', 'name']), ...layout('o', ['id', 'person', 'total'])];

test('NestedLoopJoin pairs each row outside with the matching rows inside', (t, P) => {
  const join = new P.NestedLoopJoin(people(), orders(), expr('p.id = o.person', both));
  t.expect('join.columns', () => join.columns, both);
  t.expect('rows of the join', () => drain(join), [
    [1, 'ana', 11, 1, 20],
    [2, 'bia', 10, 2, 50],
    [2, 'bia', 12, 2, 5],
  ]);
});

test('NestedLoopJoin opens the inside again for every row outside', (t, P) => {
  const outside = people();
  const inside = orders();
  t.do('drain the join', () => drain(new P.NestedLoopJoin(outside, inside, expr('p.id = o.person', both))));
  t.expect('times the inside was opened', () => inside.opens, 4);
  t.expect('rows read from the inside', () => inside.pulls, 20);
  t.expect('times the outside was opened', () => outside.opens, 1);
});

test('Without a condition, every pair', (t, P) => {
  const a = new Rows(layout('a', ['x']), [[1], [2]]);
  const b = new Rows(layout('b', ['y']), [['p'], ['q'], ['r']]);
  t.expect('rows of the join with no ON', () => drain(new P.NestedLoopJoin(a, b, null)), [[1, 'p'], [1, 'q'], [1, 'r'], [2, 'p'], [2, 'q'], [2, 'r']]);
  t.expect('rows of a join with an empty side', () => drain(new P.NestedLoopJoin(new Rows(layout('a', ['x']), []), b, null)), []);
});

test('The condition is judged by truth(), as in a Filter', (t, P) => {
  const outer = () => new Rows(layout('a', ['n']), [[1], [2]]);
  const inner = () => new Rows(layout('b', ['ok']), [[5], [0], ['abc'], ['3 apples'], [null], [-1]]);
  const join = new P.NestedLoopJoin(outer(), inner(), expr('b.ok', [...outer().columns, ...inner().columns]));
  t.expect('ON b.ok: 5, a text that starts with 3, and -1 are true', () => drain(join),
    [[1, 5], [1, '3 apples'], [1, -1], [2, 5], [2, '3 apples'], [2, -1]]);
});

test('HashJoin gives the same rows, in the same order', (t, P) => {
  const join = new P.HashJoin(people(), orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  t.expect('join.columns', () => join.columns, both);
  t.expect('rows of the join', () => drain(join), [
    [1, 'ana', 11, 1, 20],
    [2, 'bia', 10, 2, 50],
    [2, 'bia', 12, 2, 5],
  ]);
});

test('HashJoin closes the inside in open()', (t, P) => {
  const inside = orders();
  const join = new P.HashJoin(people(), inside, expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  t.do('join.open()', () => join.open());
  t.expect('times the inside was closed', () => inside.closes, 1);
});

test('HashJoin reads the inside once', (t, P) => {
  const outside = people();
  const inside = orders();
  t.do('drain the join', () => drain(new P.HashJoin(outside, inside, expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])))));
  t.expect('times the inside was opened', () => inside.opens, 1);
  t.expect('rows read from the inside', () => inside.pulls, 5);
  t.expect('rows read from the outside', () => outside.pulls, 4);
});

test('In a hash join, NULL matches nothing and 1 is not \'1\'', (t, P) => {
  const a = new Rows(layout('a', ['k']), [[null], [1], ['1'], [2.0], ['x']]);
  const b = new Rows(layout('b', ['k', 'tag']), [[null, 'n'], ['1', 's'], [1, 'i'], [2, 'two'], [1, 'i2']]);
  const join = new P.HashJoin(a, b, expr('k', layout('a', ['k'])), expr('k', layout('b', ['k', 'tag'])));
  t.expect('rows of the join', () => drain(join), [
    [1, 1, 'i'], [1, 1, 'i2'], ['1', '1', 's'], [2, 2, 'two'],
  ]);
});

test('0, an empty text and a fraction are keys like any other', (t, P) => {
  const outer = new Rows(layout('a', ['k']), [[0], [''], [2.5], [null]]);
  const inner = new Rows(layout('b', ['k', 'n']), [[0, 'zero'], ['', 'empty'], [null, 'null'], [2, 'two'], [2.5, 'half'], [3, 'three']]);
  const key = (table: string) => expr(`${table}.k`, layout(table, ['k']));
  t.expect('a.k = b.k', () => drain(new P.HashJoin(outer, inner, key('a'), key('b'))), [[0, 0, 'zero'], ['', '', 'empty'], [2.5, 2.5, 'half']]);
});

test('A join opened again gives the same rows', (t, P) => {
  const hash = new P.HashJoin(people(), orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  const loop = new P.NestedLoopJoin(people(), orders(), expr('p.id = o.person', both));
  t.expect('HashJoin, first time', () => drain(hash).length, 3);
  t.expect('HashJoin, second time', () => drain(hash).length, 3);
  t.expect('NestedLoopJoin, first time', () => drain(loop).length, 3);
  t.expect('NestedLoopJoin, second time', () => drain(loop).length, 3);
});

// Sales [city, product, amount]: two cities, a NULL city, and a NULL amount.
function sales(): Rows {
  return new Rows(layout('s', ['city', 'product', 'amount']), [
    ['Recife', 'tea', 10], ['Natal', 'tea', 4], ['Recife', 'cake', 25], [null, 'tea', 7],
    ['Natal', 'cake', null], ['Recife', 'tea', 3.5],
  ]);
}
const saleColumns = layout('s', ['city', 'product', 'amount']);

test('GroupBy gives one row per group, in key order', (t, P) => {
  const amount = expr('amount', saleColumns);
  const group = new P.GroupBy(sales(), [expr('city', saleColumns)], [
    { fn: 'count', arg: null }, { fn: 'count', arg: amount }, { fn: 'sum', arg: amount },
    { fn: 'min', arg: amount }, { fn: 'max', arg: amount }, { fn: 'avg', arg: amount },
  ]);
  t.expect('columns in group.columns', () => group.columns.length, 7);
  t.expect('[city, count(*), count(amount), sum, min, max, avg]', () => drain(group), [
    [null, 1, 1, 7, 7, 7, 7],
    ['Natal', 2, 1, 4, 4, 4, 4],
    ['Recife', 3, 3, 38.5, 3.5, 25, 38.5 / 3],
  ]);
});

test('Two keys, and min and max over text', (t, P) => {
  const group = new P.GroupBy(sales(), [expr('product', saleColumns), expr('city', saleColumns)], [
    { fn: 'count', arg: null }, { fn: 'min', arg: expr('city', saleColumns) },
  ]);
  t.expect('[product, city, count(*), min(city)]', () => drain(group), [
    ['cake', 'Natal', 1, 'Natal'], ['cake', 'Recife', 1, 'Recife'],
    ['tea', null, 1, null], ['tea', 'Natal', 1, 'Natal'], ['tea', 'Recife', 2, 'Recife'],
  ]);
  const whole = new P.GroupBy(sales(), [], [{ fn: 'min', arg: expr('product', saleColumns) }, { fn: 'max', arg: expr('city', saleColumns) }]);
  t.expect('min(product), max(city) over every row', () => drain(whole), [['cake', 'Recife']]);
});

// As text 10 comes before 9; by compareKeys, NULL first, then numbers by value, then text.
test('GroupBy sorts numbers by value, and text after them', (t, P) => {
  const columns = layout('t', ['g', 'n']);
  const rows = () => new Rows(columns, [['a', 10], ['a', '10'], ['b', 9], ['a', 9], ['a', null], ['b', 100], ['a', 10]]);
  const one = new P.GroupBy(rows(), [expr('n', columns)], [{ fn: 'count', arg: null }]);
  t.expect('[n, count(*)]', () => drain(one), [[null, 1], [9, 2], [10, 2], [100, 1], ['10', 1]]);
  const two = new P.GroupBy(rows(), [expr('g', columns), expr('n', columns)], [{ fn: 'count', arg: null }]);
  t.expect('[g, n, count(*)]', () => drain(two), [
    ['a', null, 1], ['a', 9, 1], ['a', 10, 2], ['a', '10', 1], ['b', 9, 1], ['b', 100, 1],
  ]);
});

test('Without keys there is always one row, even with no input', (t, P) => {
  const empty = new Rows(saleColumns, []);
  const amount = expr('amount', saleColumns);
  const group = new P.GroupBy(empty, [], [
    { fn: 'count', arg: null }, { fn: 'count', arg: amount }, { fn: 'sum', arg: amount },
    { fn: 'min', arg: amount }, { fn: 'max', arg: amount }, { fn: 'avg', arg: amount },
  ]);
  t.expect('rows of GroupBy over nothing', () => drain(group), [[0, 0, null, null, null, null]]);
  const keyed = new P.GroupBy(new Rows(saleColumns, []), [expr('city', saleColumns)], [{ fn: 'count', arg: null }]);
  t.expect('rows of GroupBy(city) over nothing', () => drain(keyed), []);
});

test('sum and avg of a group with only NULL are NULL', (t, P) => {
  const rows = new Rows(layout('t', ['g', 'v']), [['a', null], ['a', null], ['b', 2], ['b', 3]]);
  const v = expr('v', layout('t', ['g', 'v']));
  const group = new P.GroupBy(rows, [expr('g', layout('t', ['g', 'v']))], [{ fn: 'sum', arg: v }, { fn: 'avg', arg: v }, { fn: 'count', arg: v }]);
  t.expect('[g, sum(v), avg(v), count(v)]', () => drain(group), [['a', null, null, 0], ['b', 5, 2.5, 2]]);
});

test('0 and an empty text are values, not NULL', (t, P) => {
  const columns = layout('t', ['v']);
  const v = expr('v', columns);
  const over = (values: Value[]) => drain(new P.GroupBy(new Rows(columns, values.map(x => [x])), [],
    [{ fn: 'count', arg: v }, { fn: 'sum', arg: v }, { fn: 'avg', arg: v }, { fn: 'min', arg: v }, { fn: 'max', arg: v }]))[0];
  t.expect('[count, sum, avg, min, max] of 3, 0 and 6', () => over([3, 0, 6]), [3, 9, 3, 0, 6]);
  t.expect('[count, sum, avg, min, max] of -3, 0 and -6', () => over([-3, 0, -6]), [3, -9, -3, -6, 0]);
  t.expect('[count, sum, avg, min, max] of 0, 0 and NULL', () => over([0, 0, null]), [2, 0, 0, 0, 0]);
  t.expect("[count, min, max] of 'b', '' and NULL", () => over(['b', '', null]).filter((_, i) => i === 0 || i > 2), [2, '', 'b']);
  t.expect("[min, max] of 10 and '9': every number comes before every text", () => over([10, '9']).slice(3), [10, '9']);
});

test('GroupBy reads its input once, in open()', (t, P) => {
  const input = sales();
  const group = new P.GroupBy(input, [expr('city', saleColumns)], [{ fn: 'count', arg: null }]);
  t.do('group.open()', () => group.open());
  t.expect('rows read from the input after open()', () => input.pulls, 6);
  t.expect('group.next()', () => group.next(), [null, 1]);
  t.do('group.close()', () => group.close());
  t.expect('rows of the same GroupBy opened again', () => drain(group), [[null, 1], ['Natal', 2], ['Recife', 3]]);
});

test('close() reaches both sides of a join', (t, P) => {
  const [a, b, c, input] = [people(), orders(), people(), sales()];
  t.do('drain NestedLoopJoin(a, b) and close it', () => drain(new P.NestedLoopJoin(a, b, null)));
  t.expect('a and b were closed', () => [a.closes >= 1, b.closes >= 1], [true, true]);
  t.do('drain HashJoin(c, orders) and close it', () => drain(new P.HashJoin(c, orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])))));
  t.expect('c was closed', () => c.closes >= 1, true);
  t.do('drain GroupBy(input) and close it', () => drain(new P.GroupBy(input, [], [{ fn: 'count', arg: null }])));
  t.expect('input was closed', () => input.closes >= 1, true);
});

// A join above opens this one again for each outside row, with no close() in between.
test('open() starts a join again even without a close()', (t, P) => {
  const hash = new P.HashJoin(people(), orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  const loop = new P.NestedLoopJoin(people(), orders(), expr('p.id = o.person', both));
  const rows = [[1, 'ana', 11, 1, 20], [2, 'bia', 10, 2, 50], [2, 'bia', 12, 2, 5]];
  t.do('open() and two next() on each join', () => {
    for (const join of [hash, loop]) {
      join.open();
      join.next();
      join.next();
    }
  });
  t.expect('rows of the same HashJoin opened again', () => drain(hash), rows);
  t.expect('rows of the same NestedLoopJoin opened again', () => drain(loop), rows);
});
