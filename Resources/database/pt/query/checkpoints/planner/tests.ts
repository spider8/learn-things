// Testes do planner. As tabelas e os índices são descritos à mão, o WHERE e o ORDER BY vêm do
// parser pronto, e cada linha de plano esperada foi conferida com o sqlite3 3.54, menos onde um
// comentário diz que o curso decide de outro jeito.

function columns(text: string): Column[] {
  const statement = parse(`CREATE TABLE x (${text})`);
  return statement.kind === 'create-table' ? statement.columns : [];
}

// customer(id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER), com índices em name e,
// criado depois dele, em age.
const customer: Source = {
  table: { name: 'customer', root: 2, columns: columns('id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER') },
  alias: 'c',
  indexes: [
    { name: 'customer_name', table: 'customer', column: 'name', root: 3 },
    { name: 'customer_age', table: 'customer', column: 'age', root: 4 },
  ],
};

// orders(id INTEGER PRIMARY KEY, person INTEGER, total INTEGER), com um índice em person.
const orders: Source = {
  table: { name: 'orders', root: 5, columns: columns('id INTEGER PRIMARY KEY, person INTEGER, total INTEGER') },
  alias: 'o',
  indexes: [{ name: 'orders_person', table: 'orders', column: 'person', root: 6 }],
};

function refs(...sources: Source[]): ColumnRef[] {
  return sources.flatMap(s => s.table.columns.map(c => ({ table: s.alias, name: c.name })));
}

// Os termos de um WHERE, cada um encaixado nas colunas de `source`.
function where(text: string, source: Source = customer): Expr[] {
  const statement = parse(`SELECT * FROM t WHERE ${text}`);
  return statement.kind === 'select' ? conjuncts(bind(statement.where!, refs(source))) : [];
}

function orderBy(text: string, source: Source = customer): OrderTerm[] {
  const statement = parse(`SELECT * FROM t ORDER BY ${text}`);
  return statement.kind === 'select' ? statement.orderBy.map(o => ({ expr: bind(o.expr, refs(source)), desc: o.desc })) : [];
}

// As posições das colunas citadas: o que a consulta lê da tabela.
function needed(names: string[], source: Source = customer): number[] {
  return names.map(n => source.table.columns.findIndex(c => c.name === n));
}

const every = needed(['id', 'name', 'city', 'age']);

// Um acesso com o índice pelo nome, para comparar com um literal curto.
function brief(access: Access) {
  return { ...access, index: access.index ? access.index.name : null };
}

function plan(P: TestPieces, terms: string | null, reads: number[] = every, order: string | null = null) {
  return brief(P.planAccess(customer, terms ? where(terms) : [], reads, order ? orderBy(order) : []));
}

const scan = { kind: 'scan', index: null, low: null, high: null, covering: false, ordered: true, explain: 'SCAN c' };

test('Sem nada que estreite, a tabela inteira', (t, P) => {
  t.expect('sem WHERE', () => plan(P, null), scan);
  t.expect("WHERE city = 'Natal'", () => plan(P, "city = 'Natal'"), scan);
  t.expect('WHERE age + 1 = 30', () => plan(P, 'age + 1 = 30'), scan);
  t.expect("WHERE id <> 5 AND name <> 'ana'", () => plan(P, "id <> 5 AND name <> 'ana'"), scan);
  t.expect('WHERE 5 <> id', () => plan(P, '5 <> id'), scan);
  t.expect('WHERE id = age', () => plan(P, 'id = age'), scan);
  t.expect('WHERE age = id + 1', () => plan(P, 'age = id + 1'), scan);
  t.expect('WHERE id + 1 = age', () => plan(P, 'id + 1 = age'), scan);
  t.expect("WHERE name = 'ana' OR age = 3", () => plan(P, "name = 'ana' OR age = 3"), scan);
});

test('Uma igualdade ou um intervalo de rowid busca na própria tabela', (t, P) => {
  const rowid = (low: Bound | null, high: Bound | null, text: string) =>
    ({ kind: 'rowid', index: null, low, high, covering: false, ordered: true, explain: 'SEARCH c USING INTEGER PRIMARY KEY ' + text });
  t.expect('WHERE id = 42', () => plan(P, 'id = 42'), rowid({ value: 42, inclusive: true }, { value: 42, inclusive: true }, '(rowid=?)'));
  t.expect('WHERE id > 10 AND id <= 20', () => plan(P, 'id > 10 AND id <= 20'), rowid({ value: 10, inclusive: false }, { value: 20, inclusive: true }, '(rowid>? AND rowid<?)'));
  t.expect('WHERE 30 = id', () => plan(P, '30 = id'), rowid({ value: 30, inclusive: true }, { value: 30, inclusive: true }, '(rowid=?)'));
  t.expect('WHERE 100 < id', () => plan(P, '100 < id'), rowid({ value: 100, inclusive: false }, null, '(rowid>?)'));
  t.expect('WHERE id < 10 AND id < 7', () => plan(P, 'id < 10 AND id < 7'), rowid(null, { value: 7, inclusive: false }, '(rowid<?)'));
  t.expect('WHERE id >= 5 AND id > 5', () => plan(P, 'id >= 5 AND id > 5'), rowid({ value: 5, inclusive: false }, null, '(rowid>?)'));
  t.expect('WHERE id < 7 AND id < 10', () => plan(P, 'id < 7 AND id < 10'), rowid(null, { value: 7, inclusive: false }, '(rowid<?)'));
  t.expect('WHERE id >= 8 AND id > 5', () => plan(P, 'id >= 8 AND id > 5'), rowid({ value: 8, inclusive: true }, null, '(rowid>?)'));
  t.expect('WHERE id <= 5 AND id < 9', () => plan(P, 'id <= 5 AND id < 9'), rowid(null, { value: 5, inclusive: true }, '(rowid<?)'));
  t.expect('WHERE id < 5 AND id <= 5', () => plan(P, 'id < 5 AND id <= 5'), rowid(null, { value: 5, inclusive: false }, '(rowid<?)'));
  t.expect('WHERE id <= 5 AND id < 5', () => plan(P, 'id <= 5 AND id < 5'), rowid(null, { value: 5, inclusive: false }, '(rowid<?)'));
  t.expect('WHERE 5 <= id', () => plan(P, '5 <= id'), rowid({ value: 5, inclusive: true }, null, '(rowid>?)'));
  t.expect('WHERE 5 > id', () => plan(P, '5 > id'), rowid(null, { value: 5, inclusive: false }, '(rowid<?)'));
  t.expect('WHERE 5 >= id', () => plan(P, '5 >= id'), rowid(null, { value: 5, inclusive: true }, '(rowid<?)'));
  t.expect('WHERE id = 5 AND id > 3', () => plan(P, 'id = 5 AND id > 3'), rowid({ value: 5, inclusive: true }, { value: 5, inclusive: true }, '(rowid=?)'));
});

test('O rowid ganha de qualquer índice', (t, P) => {
  t.expect("WHERE name = 'ana' AND id = 3", () => plan(P, "name = 'ana' AND id = 3").explain, 'SEARCH c USING INTEGER PRIMARY KEY (rowid=?)');
  // A regra do curso: o sqlite3 usa os dois, customer_age (age=? AND rowid<?).
  t.expect("WHERE age = 20 AND id < 50", () => plan(P, 'age = 20 AND id < 50').explain, 'SEARCH c USING INTEGER PRIMARY KEY (rowid<?)');
});

test('Uma igualdade numa coluna com índice busca no índice', (t, P) => {
  t.expect("SELECT * … WHERE name = 'ana'", () => plan(P, "name = 'ana'"), {
    kind: 'index', index: 'customer_name', low: { value: 'ana', inclusive: true }, high: { value: 'ana', inclusive: true },
    covering: false, ordered: true, explain: 'SEARCH c USING INDEX customer_name (name=?)',
  });
  t.expect("SELECT * … WHERE age >= 18 AND age < 30", () => plan(P, 'age >= 18 AND age < 30'), {
    kind: 'index', index: 'customer_age', low: { value: 18, inclusive: true }, high: { value: 30, inclusive: false },
    covering: false, ordered: true, explain: 'SEARCH c USING INDEX customer_age (age>? AND age<?)',
  });
  t.expect('WHERE age = 0', () => plan(P, 'age = 0').explain, 'SEARCH c USING INDEX customer_age (age=?)');
  t.expect("WHERE name = ''", () => plan(P, "name = ''").explain, 'SEARCH c USING INDEX customer_name (name=?)');
});

test('O índice cobre a consulta quando tem toda coluna lida', (t, P) => {
  t.expect("SELECT id, name … WHERE name = 'ana'", () => plan(P, "name = 'ana'", needed(['id', 'name'])).explain, 'SEARCH c USING COVERING INDEX customer_name (name=?)');
  t.expect("SELECT id, name … WHERE name = 'ana': covering", () => plan(P, "name = 'ana'", needed(['id', 'name'])).covering, true);
  t.expect("SELECT name, age … WHERE name = 'ana'", () => plan(P, "name = 'ana'", needed(['name', 'age'])).explain, 'SEARCH c USING INDEX customer_name (name=?)');
  t.expect('SELECT id … WHERE age > 60', () => plan(P, 'age > 60', needed(['id', 'age'])).explain, 'SEARCH c USING COVERING INDEX customer_age (age>?)');
});

test('Uma igualdade ganha de um intervalo, e no empate ganha o índice criado por último', (t, P) => {
  t.expect("WHERE age > 30 AND name = 'ana'", () => plan(P, "age > 30 AND name = 'ana'").explain, 'SEARCH c USING INDEX customer_name (name=?)');
  t.expect("WHERE name = 'ana' AND age = 30", () => plan(P, "name = 'ana' AND age = 30").explain, 'SEARCH c USING INDEX customer_age (age=?)');
  t.expect("WHERE name > 'b' AND age < 9", () => plan(P, "name > 'b' AND age < 9").explain, 'SEARCH c USING INDEX customer_age (age<?)');
  const twice: Source = { ...customer, indexes: [...customer.indexes, { name: 'customer_name_2', table: 'customer', column: 'name', root: 7 }] };
  t.expect('ORDER BY name, com um segundo índice em name', () => P.planAccess(twice, [], every, orderBy('name')).explain, 'SCAN c USING INDEX customer_name_2');
});

test('Entre um número e um texto, o texto é o limite mais alto', (t, P) => {
  const range = (terms: string) => { const p = plan(P, terms); return { low: p.low, high: p.high }; };
  t.expect("WHERE name > 5 AND name > 'b'", () => range("name > 5 AND name > 'b'"), { low: { value: 'b', inclusive: false }, high: null });
  t.expect("WHERE name > 'b' AND name > 5", () => range("name > 'b' AND name > 5"), { low: { value: 'b', inclusive: false }, high: null });
  t.expect("WHERE name < 'b' AND name < 5", () => range("name < 'b' AND name < 5"), { low: null, high: { value: 5, inclusive: false } });
  t.expect("WHERE name <= 5 AND name < 'b'", () => range("name <= 5 AND name < 'b'"), { low: null, high: { value: 5, inclusive: true } });
});

test('IS NULL pode usar um índice, = NULL não estreita nada', (t, P) => {
  t.expect('WHERE name IS NULL', () => plan(P, 'name IS NULL'), {
    kind: 'index', index: 'customer_name', low: { value: null, inclusive: true }, high: { value: null, inclusive: true },
    covering: false, ordered: true, explain: 'SEARCH c USING INDEX customer_name (name=?)',
  });
  t.expect('WHERE name = NULL', () => plan(P, 'name = NULL'), scan);
  t.expect('WHERE NULL = name', () => plan(P, 'NULL = name'), scan);
  t.expect('WHERE name IS NOT NULL', () => plan(P, 'name IS NOT NULL'), scan);
});

test('ORDER BY numa coluna com índice lê o índice em ordem', (t, P) => {
  t.expect('ORDER BY name', () => plan(P, null, every, 'name'), {
    kind: 'index', index: 'customer_name', low: null, high: null, covering: false, ordered: true, explain: 'SCAN c USING INDEX customer_name',
  });
  t.expect('ORDER BY name, id', () => plan(P, null, every, 'name, id').explain, 'SCAN c USING INDEX customer_name');
  t.expect('SELECT id, age … ORDER BY age', () => plan(P, null, needed(['id', 'age']), 'age').explain, 'SCAN c USING COVERING INDEX customer_age');
  t.expect('ORDER BY name DESC', () => plan(P, null, every, 'name DESC'), { ...scan, ordered: false });
  t.expect('ORDER BY city', () => plan(P, null, every, 'city'), { ...scan, ordered: false });
  t.expect('ORDER BY name, age', () => plan(P, null, every, 'name, age'), { ...scan, ordered: false });
  t.expect('ORDER BY id', () => plan(P, null, every, 'id'), scan);
});

test('Um índice que cobre é menor de ler do que a tabela', (t, P) => {
  t.expect('SELECT name FROM customer', () => plan(P, null, needed(['name'])), {
    kind: 'index', index: 'customer_name', low: null, high: null, covering: true, ordered: true, explain: 'SCAN c USING COVERING INDEX customer_name',
  });
  t.expect('SELECT count(*) FROM customer', () => plan(P, null, []).explain, 'SCAN c USING COVERING INDEX customer_age');
  t.expect('SELECT id FROM customer', () => plan(P, null, needed(['id'])).explain, 'SCAN c USING COVERING INDEX customer_age');
  t.expect('SELECT name, age FROM customer', () => plan(P, null, needed(['name', 'age'])), scan);
  t.expect('SELECT name FROM customer ORDER BY id', () => plan(P, null, needed(['id', 'name']), 'id'), scan);
});

test('Entradas com o mesmo valor já estão na ordem do rowid', (t, P) => {
  t.expect("WHERE name = 'ana' ORDER BY id", () => plan(P, "name = 'ana'", every, 'id').ordered, true);
  t.expect("WHERE name = 'ana' AND name > 'a' ORDER BY id", () => plan(P, "name = 'ana' AND name > 'a'", every, 'id').ordered, true);
  t.expect("WHERE name = 'ana' ORDER BY city", () => plan(P, "name = 'ana'", every, 'city').ordered, false);
  t.expect("WHERE name > 'ana' ORDER BY id", () => plan(P, "name > 'ana'", every, 'id').ordered, false);
  t.expect("WHERE name > 'ana' ORDER BY name", () => plan(P, "name > 'ana'", every, 'name').ordered, true);
  t.expect('WHERE id > 5 ORDER BY id', () => plan(P, 'id > 5', every, 'id').ordered, true);
  t.expect('WHERE id > 5 ORDER BY age', () => plan(P, 'id > 5', every, 'age').ordered, false);
});

// Um plano de junção, com a chave de fora mostrada como a posição que ela lê.
function join(P: TestPieces, inside: Source, outside: Source, on: string | null) {
  let bound: Expr | null = null;
  if (on) {
    const statement = parse(`SELECT * FROM t WHERE ${on}`);
    if (statement.kind === 'select') bound = bind(statement.where!, refs(outside, inside));
  }
  const p = P.planJoin(inside, bound, outside.table.columns.length);
  return {
    kind: p.kind, index: p.index ? p.index.name : null,
    outerKey: p.outerKey && p.outerKey.kind === 'column' ? p.outerKey.index : p.outerKey,
    innerColumn: p.innerColumn, explain: p.explain,
  };
}

test('O lado de dentro de uma junção: pelo rowid, por índice, por hash, ou um laço', (t, P) => {
  t.expect('FROM orders o JOIN customer c ON c.id = o.person', () => join(P, customer, orders, 'c.id = o.person'),
    { kind: 'rowid', index: null, outerKey: 1, innerColumn: 0, explain: 'SEARCH c USING INTEGER PRIMARY KEY (rowid=?)' });
  t.expect('FROM customer c JOIN orders o ON o.person = c.id', () => join(P, orders, customer, 'o.person = c.id'),
    { kind: 'index', index: 'orders_person', outerKey: 0, innerColumn: 1, explain: 'SEARCH o USING INDEX orders_person (person=?)' });
  t.expect('FROM customer c JOIN orders o ON c.age = o.total', () => join(P, orders, customer, 'c.age = o.total'),
    { kind: 'hash', index: null, outerKey: 3, innerColumn: 2, explain: 'SEARCH o USING HASH TABLE (total=?)' });
  t.expect('FROM customer c JOIN orders o ON o.total > c.age', () => join(P, orders, customer, 'o.total > c.age'),
    { kind: 'loop', index: null, outerKey: null, innerColumn: -1, explain: 'SCAN o' });
  t.expect('FROM customer c, orders o', () => join(P, orders, customer, null),
    { kind: 'loop', index: null, outerKey: null, innerColumn: -1, explain: 'SCAN o' });
});

test('Uma junção usa a melhor igualdade do ON', (t, P) => {
  t.expect('ON o.total = c.age AND o.person = c.id', () => join(P, orders, customer, 'o.total = c.age AND o.person = c.id').explain, 'SEARCH o USING INDEX orders_person (person=?)');
  t.expect('ON o.person = c.id AND o.total > 5', () => join(P, orders, customer, 'o.person = c.id AND o.total > 5').kind, 'index');
  t.expect('ON c.city = o.total AND c.id = o.person', () => join(P, customer, orders, 'c.city = o.total AND c.id = o.person').kind, 'rowid');
  t.expect('ON o.person = 5', () => join(P, orders, customer, 'o.person = 5').kind, 'loop');
  t.expect('ON o.person = o.id', () => join(P, orders, customer, 'o.person = o.id').kind, 'loop');
  t.expect('ON o.id = o.person', () => join(P, orders, customer, 'o.id = o.person').kind, 'loop');
  t.expect('ON c.id = c.age', () => join(P, orders, customer, 'c.id = c.age').kind, 'loop');
  t.expect('ON o.person = c.id, com c dentro', () => join(P, customer, orders, 'o.person = c.id').kind, 'rowid');
  t.expect('ON o.total > 5 AND o.person = c.id', () => join(P, orders, customer, 'o.total > 5 AND o.person = c.id').kind, 'index');
  t.expect('ON c.age = o.total AND o.person = c.id, sem índice em o', () => join(P, { ...orders, indexes: [] }, customer, 'c.age = o.total AND o.person = c.id').explain, 'SEARCH o USING HASH TABLE (total=?)');
  t.expect('ON o.person = c.id AND o.id = c.age', () => join(P, orders, customer, 'o.person = c.id AND o.id = c.age').kind, 'rowid');
  t.expect('ON o.person = c.id OR o.total = c.age', () => join(P, orders, customer, 'o.person = c.id OR o.total = c.age').kind, 'loop');
});

// O sqlite3 também busca a tabela pelo rowid aqui, e não acha nada; a regra do curso pede um número.
test('Um texto comparado com o rowid não é um intervalo', (t, P) => {
  t.expect("WHERE id = 'ana'", () => plan(P, "id = 'ana'"), scan);
  t.expect("WHERE id > 'a' AND id < 9", () => plan(P, "id > 'a' AND id < 9").explain, 'SEARCH c USING INTEGER PRIMARY KEY (rowid<?)');
});
