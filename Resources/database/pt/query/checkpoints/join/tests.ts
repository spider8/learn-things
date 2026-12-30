// Testes de junção e agrupamento. Os dois lados de uma junção são Rows, que contam quantas vezes
// foram abertos e quantas linhas saíram deles, e as expressões vêm do parser pronto.

function layout(table: string, names: string[]): ColumnRef[] {
  return names.map(name => ({ table, name }));
}

// Uma expressão sobre as colunas de `refs`: 'p.id = o.person' sobre pessoas e depois pedidos.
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

// Pessoas [id, name] e pedidos [id, person, total]. A pessoa 2 tem dois pedidos, a 3 nenhum, e
// o pedido 13 não é de ninguém.
function people(): Rows {
  return new Rows(layout('p', ['id', 'name']), [[1, 'ana'], [2, 'bia'], [3, 'caio'], [null, 'dora']]);
}

function orders(): Rows {
  return new Rows(layout('o', ['id', 'person', 'total']), [[10, 2, 50], [11, 1, 20], [12, 2, 5], [13, null, 99], [14, 9, 1]]);
}

const both = [...layout('p', ['id', 'name']), ...layout('o', ['id', 'person', 'total'])];

test('NestedLoopJoin junta cada linha de fora com as linhas de dentro que batem', (t, P) => {
  const join = new P.NestedLoopJoin(people(), orders(), expr('p.id = o.person', both));
  t.expect('join.columns', () => join.columns, both);
  t.expect('linhas da junção', () => drain(join), [
    [1, 'ana', 11, 1, 20],
    [2, 'bia', 10, 2, 50],
    [2, 'bia', 12, 2, 5],
  ]);
});

test('NestedLoopJoin abre o lado de dentro de novo para cada linha de fora', (t, P) => {
  const outside = people();
  const inside = orders();
  t.do('esgotar a junção', () => drain(new P.NestedLoopJoin(outside, inside, expr('p.id = o.person', both))));
  t.expect('vezes que o lado de dentro foi aberto', () => inside.opens, 4);
  t.expect('linhas lidas do lado de dentro', () => inside.pulls, 20);
  t.expect('vezes que o lado de fora foi aberto', () => outside.opens, 1);
});

test('Sem condição, todos os pares', (t, P) => {
  const a = new Rows(layout('a', ['x']), [[1], [2]]);
  const b = new Rows(layout('b', ['y']), [['p'], ['q'], ['r']]);
  t.expect('linhas da junção sem ON', () => drain(new P.NestedLoopJoin(a, b, null)), [[1, 'p'], [1, 'q'], [1, 'r'], [2, 'p'], [2, 'q'], [2, 'r']]);
  t.expect('linhas de uma junção com um lado vazio', () => drain(new P.NestedLoopJoin(new Rows(layout('a', ['x']), []), b, null)), []);
});

test('A condição é julgada pelo truth(), como num Filter', (t, P) => {
  const outer = () => new Rows(layout('a', ['n']), [[1], [2]]);
  const inner = () => new Rows(layout('b', ['ok']), [[5], [0], ['abc'], ['3 apples'], [null], [-1]]);
  const join = new P.NestedLoopJoin(outer(), inner(), expr('b.ok', [...outer().columns, ...inner().columns]));
  t.expect('ON b.ok: 5, um texto que começa com 3 e -1 são verdadeiros', () => drain(join),
    [[1, 5], [1, '3 apples'], [1, -1], [2, 5], [2, '3 apples'], [2, -1]]);
});

test('HashJoin dá as mesmas linhas, na mesma ordem', (t, P) => {
  const join = new P.HashJoin(people(), orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  t.expect('join.columns', () => join.columns, both);
  t.expect('linhas da junção', () => drain(join), [
    [1, 'ana', 11, 1, 20],
    [2, 'bia', 10, 2, 50],
    [2, 'bia', 12, 2, 5],
  ]);
});

test('HashJoin fecha o lado de dentro no open()', (t, P) => {
  const inside = orders();
  const join = new P.HashJoin(people(), inside, expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  t.do('join.open()', () => join.open());
  t.expect('vezes que o lado de dentro foi fechado', () => inside.closes, 1);
});

test('HashJoin lê o lado de dentro uma vez só', (t, P) => {
  const outside = people();
  const inside = orders();
  t.do('esgotar a junção', () => drain(new P.HashJoin(outside, inside, expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])))));
  t.expect('vezes que o lado de dentro foi aberto', () => inside.opens, 1);
  t.expect('linhas lidas do lado de dentro', () => inside.pulls, 5);
  t.expect('linhas lidas do lado de fora', () => outside.pulls, 4);
});

test('Numa junção por hash, NULL não bate com nada e 1 não é \'1\'', (t, P) => {
  const a = new Rows(layout('a', ['k']), [[null], [1], ['1'], [2.0], ['x']]);
  const b = new Rows(layout('b', ['k', 'tag']), [[null, 'n'], ['1', 's'], [1, 'i'], [2, 'two'], [1, 'i2']]);
  const join = new P.HashJoin(a, b, expr('k', layout('a', ['k'])), expr('k', layout('b', ['k', 'tag'])));
  t.expect('linhas da junção', () => drain(join), [
    [1, 1, 'i'], [1, 1, 'i2'], ['1', '1', 's'], [2, 2, 'two'],
  ]);
});

test('0, um texto vazio e uma fração são chaves como as outras', (t, P) => {
  const outer = new Rows(layout('a', ['k']), [[0], [''], [2.5], [null]]);
  const inner = new Rows(layout('b', ['k', 'n']), [[0, 'zero'], ['', 'empty'], [null, 'null'], [2, 'two'], [2.5, 'half'], [3, 'three']]);
  const key = (table: string) => expr(`${table}.k`, layout(table, ['k']));
  t.expect('a.k = b.k', () => drain(new P.HashJoin(outer, inner, key('a'), key('b'))), [[0, 0, 'zero'], ['', '', 'empty'], [2.5, 2.5, 'half']]);
});

test('Uma junção aberta de novo dá as mesmas linhas', (t, P) => {
  const hash = new P.HashJoin(people(), orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  const loop = new P.NestedLoopJoin(people(), orders(), expr('p.id = o.person', both));
  t.expect('HashJoin, primeira vez', () => drain(hash).length, 3);
  t.expect('HashJoin, segunda vez', () => drain(hash).length, 3);
  t.expect('NestedLoopJoin, primeira vez', () => drain(loop).length, 3);
  t.expect('NestedLoopJoin, segunda vez', () => drain(loop).length, 3);
});

// Vendas [city, product, amount]: duas cidades, uma cidade NULL e um valor NULL.
function sales(): Rows {
  return new Rows(layout('s', ['city', 'product', 'amount']), [
    ['Recife', 'tea', 10], ['Natal', 'tea', 4], ['Recife', 'cake', 25], [null, 'tea', 7],
    ['Natal', 'cake', null], ['Recife', 'tea', 3.5],
  ]);
}
const saleColumns = layout('s', ['city', 'product', 'amount']);

test('GroupBy dá uma linha por grupo, na ordem da chave', (t, P) => {
  const amount = expr('amount', saleColumns);
  const group = new P.GroupBy(sales(), [expr('city', saleColumns)], [
    { fn: 'count', arg: null }, { fn: 'count', arg: amount }, { fn: 'sum', arg: amount },
    { fn: 'min', arg: amount }, { fn: 'max', arg: amount }, { fn: 'avg', arg: amount },
  ]);
  t.expect('colunas em group.columns', () => group.columns.length, 7);
  t.expect('[city, count(*), count(amount), sum, min, max, avg]', () => drain(group), [
    [null, 1, 1, 7, 7, 7, 7],
    ['Natal', 2, 1, 4, 4, 4, 4],
    ['Recife', 3, 3, 38.5, 3.5, 25, 38.5 / 3],
  ]);
});

test('Duas chaves, e min e max sobre texto', (t, P) => {
  const group = new P.GroupBy(sales(), [expr('product', saleColumns), expr('city', saleColumns)], [
    { fn: 'count', arg: null }, { fn: 'min', arg: expr('city', saleColumns) },
  ]);
  t.expect('[product, city, count(*), min(city)]', () => drain(group), [
    ['cake', 'Natal', 1, 'Natal'], ['cake', 'Recife', 1, 'Recife'],
    ['tea', null, 1, null], ['tea', 'Natal', 1, 'Natal'], ['tea', 'Recife', 2, 'Recife'],
  ]);
  const whole = new P.GroupBy(sales(), [], [{ fn: 'min', arg: expr('product', saleColumns) }, { fn: 'max', arg: expr('city', saleColumns) }]);
  t.expect('min(product), max(city) sobre todas as linhas', () => drain(whole), [['cake', 'Recife']]);
});

// 10 vem antes de 9 como texto; pelo compareKeys, NULL, depois números pelo valor, depois texto.
test('GroupBy ordena números pelo valor, e texto depois deles', (t, P) => {
  const columns = layout('t', ['g', 'n']);
  const rows = () => new Rows(columns, [['a', 10], ['a', '10'], ['b', 9], ['a', 9], ['a', null], ['b', 100], ['a', 10]]);
  const one = new P.GroupBy(rows(), [expr('n', columns)], [{ fn: 'count', arg: null }]);
  t.expect('[n, count(*)]', () => drain(one), [[null, 1], [9, 2], [10, 2], [100, 1], ['10', 1]]);
  const two = new P.GroupBy(rows(), [expr('g', columns), expr('n', columns)], [{ fn: 'count', arg: null }]);
  t.expect('[g, n, count(*)]', () => drain(two), [
    ['a', null, 1], ['a', 9, 1], ['a', 10, 2], ['a', '10', 1], ['b', 9, 1], ['b', 100, 1],
  ]);
});

test('Sem chave há sempre uma linha, mesmo sem entrada', (t, P) => {
  const empty = new Rows(saleColumns, []);
  const amount = expr('amount', saleColumns);
  const group = new P.GroupBy(empty, [], [
    { fn: 'count', arg: null }, { fn: 'count', arg: amount }, { fn: 'sum', arg: amount },
    { fn: 'min', arg: amount }, { fn: 'max', arg: amount }, { fn: 'avg', arg: amount },
  ]);
  t.expect('linhas de GroupBy sobre nada', () => drain(group), [[0, 0, null, null, null, null]]);
  const keyed = new P.GroupBy(new Rows(saleColumns, []), [expr('city', saleColumns)], [{ fn: 'count', arg: null }]);
  t.expect('linhas de GroupBy(city) sobre nada', () => drain(keyed), []);
});

test('sum e avg de um grupo só com NULL são NULL', (t, P) => {
  const rows = new Rows(layout('t', ['g', 'v']), [['a', null], ['a', null], ['b', 2], ['b', 3]]);
  const v = expr('v', layout('t', ['g', 'v']));
  const group = new P.GroupBy(rows, [expr('g', layout('t', ['g', 'v']))], [{ fn: 'sum', arg: v }, { fn: 'avg', arg: v }, { fn: 'count', arg: v }]);
  t.expect('[g, sum(v), avg(v), count(v)]', () => drain(group), [['a', null, null, 0], ['b', 5, 2.5, 2]]);
});

test('0 e um texto vazio são valores, e não NULL', (t, P) => {
  const columns = layout('t', ['v']);
  const v = expr('v', columns);
  const over = (values: Value[]) => drain(new P.GroupBy(new Rows(columns, values.map(x => [x])), [],
    [{ fn: 'count', arg: v }, { fn: 'sum', arg: v }, { fn: 'avg', arg: v }, { fn: 'min', arg: v }, { fn: 'max', arg: v }]))[0];
  t.expect('[count, sum, avg, min, max] de 3, 0 e 6', () => over([3, 0, 6]), [3, 9, 3, 0, 6]);
  t.expect('[count, sum, avg, min, max] de -3, 0 e -6', () => over([-3, 0, -6]), [3, -9, -3, -6, 0]);
  t.expect('[count, sum, avg, min, max] de 0, 0 e NULL', () => over([0, 0, null]), [2, 0, 0, 0, 0]);
  t.expect("[count, min, max] de 'b', '' e NULL", () => over(['b', '', null]).filter((_, i) => i === 0 || i > 2), [2, '', 'b']);
  t.expect("[min, max] de 10 e '9': todo número vem antes de todo texto", () => over([10, '9']).slice(3), [10, '9']);
});

test('GroupBy lê a entrada uma vez, no open()', (t, P) => {
  const input = sales();
  const group = new P.GroupBy(input, [expr('city', saleColumns)], [{ fn: 'count', arg: null }]);
  t.do('group.open()', () => group.open());
  t.expect('linhas lidas da entrada depois do open()', () => input.pulls, 6);
  t.expect('group.next()', () => group.next(), [null, 1]);
  t.do('group.close()', () => group.close());
  t.expect('linhas do mesmo GroupBy aberto de novo', () => drain(group), [[null, 1], ['Natal', 2], ['Recife', 3]]);
});

test('close() chega aos dois lados de uma junção', (t, P) => {
  const [a, b, c, input] = [people(), orders(), people(), sales()];
  t.do('esgotar NestedLoopJoin(a, b) e fechar', () => drain(new P.NestedLoopJoin(a, b, null)));
  t.expect('a e b foram fechados', () => [a.closes >= 1, b.closes >= 1], [true, true]);
  t.do('esgotar HashJoin(c, orders) e fechar', () => drain(new P.HashJoin(c, orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])))));
  t.expect('c foi fechado', () => c.closes >= 1, true);
  t.do('esgotar GroupBy(input) e fechar', () => drain(new P.GroupBy(input, [], [{ fn: 'count', arg: null }])));
  t.expect('input foi fechado', () => input.closes >= 1, true);
});

// Uma junção acima abre esta de novo para cada linha de fora, sem close() no meio.
test('open() recomeça uma junção mesmo sem um close()', (t, P) => {
  const hash = new P.HashJoin(people(), orders(), expr('p.id', both), expr('person', layout('o', ['id', 'person', 'total'])));
  const loop = new P.NestedLoopJoin(people(), orders(), expr('p.id = o.person', both));
  const rows = [[1, 'ana', 11, 1, 20], [2, 'bia', 10, 2, 50], [2, 'bia', 12, 2, 5]];
  t.do('open() e dois next() em cada junção', () => {
    for (const join of [hash, loop]) {
      join.open();
      join.next();
      join.next();
    }
  });
  t.expect('linhas do mesmo HashJoin aberto de novo', () => drain(hash), rows);
  t.expect('linhas do mesmo NestedLoopJoin aberto de novo', () => drain(loop), rows);
});
