// Testes do catálogo. O pager, os cursores e o insertRow são os de referência; as linhas da
// sqlite_schema são lidas direto da página 1, nunca pela peça que está sendo testada.

// Um arquivo só com a página 1.
function emptyFile(P: TestPieces): Pager {
  return new P.Pager(new Disk(), 64);
}

// As colunas de um CREATE TABLE, como o parser as entrega: 'id INTEGER PRIMARY KEY, name TEXT'.
function columns(text: string): Column[] {
  const statement = parse(`CREATE TABLE x (${text})`);
  return statement.kind === 'create-table' ? statement.columns : [];
}

// Todas as linhas da sqlite_schema, lidas da página 1 com o cursor de referência: [rowid, type, name, tbl_name, rootpage, sql].
function schemaRows(pager: Pager): Value[][] {
  const out: Value[][] = [];
  const cursor = new Cursor(pager, 1);
  for (let ok = cursor.first(); ok; ok = cursor.next()) out.push([cursor.rowid(), ...cursor.record()]);
  return out;
}

// A versão do esquema: os bytes 40 a 43 do cabeçalho do arquivo.
function cookie(pager: Pager): number {
  return getU32(pager.page(1).data, Header.SCHEMA_COOKIE);
}

// Todas as chaves de um índice, em ordem, lidas com o cursor de referência.
function indexKeys(pager: Pager, root: number): Value[][] {
  const out: Value[][] = [];
  const cursor = new IndexCursor(pager, root);
  for (let ok = cursor.first(); ok && out.length < 1000; ok = cursor.next()) out.push(cursor.key());
  return out;
}

// A mensagem do erro que uma ação lança, ou null quando ela não lança nada.
function error(action: () => unknown): string | null {
  try {
    action();
    return null;
  } catch (e: any) {
    if (__tests.isMistake(e)) throw e;
    return String(e?.message ?? e);
  }
}

function kindOf(pager: Pager, n: number): number {
  return n >= 1 && n <= pager.pageCount ? pager.page(n).data[n === 1 ? 100 : 0] : -1;
}

test('Um arquivo novo não tem tabelas nem índices', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.expect('catalog.tables()', () => catalog.tables(), []);
  t.expect('catalog.indexes()', () => catalog.indexes(), []);
  t.expect('versão do esquema', () => cookie(pager), 0);
  t.do("catalog.createTable('t', [id INTEGER PRIMARY KEY], true)", () => { catalog.createTable('t', columns('id INTEGER PRIMARY KEY'), true); });
  t.expect('quantas tabelas agora', () => catalog.tables().length, 1);
});

test('createTable grava uma linha na sqlite_schema', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  let made: TableInfo | null = null;
  t.do("catalog.createTable('person', [id INTEGER PRIMARY KEY, name TEXT, height REAL], true)", () => {
    made = catalog.createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT, height REAL'), true);
  });
  t.expect('a tabela que ele devolve', () => made, { name: 'person', root: 2, columns: columns('id INTEGER PRIMARY KEY, name TEXT, height REAL'), strict: true });
  t.expect('as linhas da sqlite_schema, lidas da página 1', () => schemaRows(pager), [
    [1, 'table', 'person', 'person', 2, 'CREATE TABLE person(id INTEGER PRIMARY KEY, name TEXT, height REAL) STRICT'],
  ]);
  t.expect('tipo da página 2, a raiz nova', () => kindOf(pager, 2), PageKind.TABLE_LEAF);
  t.expect('células na página 2', () => pager.page(2).cellCount, 0);
});

test('Sem STRICT, os tipos ficam como foram declarados', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  const declared = 'id INTEGER PRIMARY KEY, title VARCHAR(80), price DECIMAL(10, 2), extra';
  let made: TableInfo | null = null;
  t.do(`catalog.createTable('book', [${declared}], false)`, () => {
    made = catalog.createTable('book', columns(declared), false);
  });
  t.do("catalog.createTable('tag', [id INTEGER PRIMARY KEY, label ANY, data BLOB], true)", () => {
    catalog.createTable('tag', columns('id INTEGER PRIMARY KEY, label ANY, data BLOB'), true);
  });
  t.expect('a tabela que ele devolve', () => made, { name: 'book', root: 2, columns: columns(declared), strict: false });
  // Uma coluna sem tipo é só o nome: sem espaço depois dele.
  t.expect('o sql de cada linha da sqlite_schema', () => schemaRows(pager).map(r => r[5]), [
    'CREATE TABLE book(id INTEGER PRIMARY KEY, title VARCHAR(80), price DECIMAL(10, 2), extra)',
    'CREATE TABLE tag(id INTEGER PRIMARY KEY, label ANY, data BLOB) STRICT',
  ]);
  t.expect('catalog.tables()', () => catalog.tables(), [
    { name: 'book', root: 2, columns: columns(declared), strict: false },
    { name: 'tag', root: 3, columns: columns('id INTEGER PRIMARY KEY, label ANY, data BLOB'), strict: true },
  ]);
});

test('Cada tabela e cada índice sobem a versão do esquema em um', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('a', [x INTEGER], true)", () => catalog.createTable('a', columns('x INTEGER'), true));
  t.expect('versão do esquema', () => cookie(pager), 1);
  t.do("catalog.createTable('b', [y TEXT], true)", () => catalog.createTable('b', columns('y TEXT'), true));
  t.expect('versão do esquema', () => cookie(pager), 2);
  t.do("catalog.createIndex('a_x', 'a', 'x')", () => catalog.createIndex('a_x', 'a', 'x'));
  t.expect('versão do esquema', () => cookie(pager), 3);
  t.expect('a página 1 está suja, esperando o flush', () => pager.isDirty(1), true);
});

test('Linhas novas vão depois da última, cada uma numa raiz nova', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("criar as tabelas a, b e c", () => {
    for (const name of ['a', 'b', 'c']) catalog.createTable(name, columns('v TEXT'), true);
  });
  t.expect('rowid, nome e raiz de cada linha', () => schemaRows(pager).map(r => [r[0], r[2], r[4]]), [[1, 'a', 2], [2, 'b', 3], [3, 'c', 4]]);
  t.expect('páginas no arquivo', () => pager.pageCount, 4);
});

test('Uma tabela apagada deixa o rowid dela para trás', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do('cria as tabelas a e b, depois tira a linha de a da sqlite_schema, como o DROP TABLE', () => {
    catalog.createTable('a', columns('v TEXT'), true);
    catalog.createTable('b', columns('v TEXT'), true);
    deleteRow(pager, 1, 1);
    putU32(pager.page(1).data, Header.SCHEMA_COOKIE, 7);
  });
  t.expect('rowids na sqlite_schema', () => schemaRows(pager).map(r => r[0]), [2]);
  t.do("catalog.createTable('c', [v TEXT], true)", () => { catalog.createTable('c', columns('v TEXT'), true); });
  t.expect('rowid e nome de cada linha', () => schemaRows(pager).map(r => [r[0], r[2]]), [[2, 'b'], [3, 'c']]);
  t.expect('schema cookie, que era 7', () => cookie(pager), 8);
});

test('A página 1 fica suja mesmo quando a linha nova vai para outra página', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do('a referência cria 60 tabelas: a sqlite_schema não cabe mais na página 1', () => {
    const reference = new Catalog(pager);
    for (let i = 1; i <= 60; i++) reference.createTable(`table_${i}`, columns('a INTEGER, b TEXT, c REAL'), true);
    pager.flush();
  });
  t.expect('tipo da página 1: interna', () => kindOf(pager, 1), 5);
  t.expect('isDirty(1)', () => pager.isDirty(1), false);
  t.do("catalog.createTable('last', [v TEXT], true)", () => { catalog.createTable('last', columns('v TEXT'), true); });
  t.expect('schema cookie', () => cookie(pager), 61);
  t.expect('isDirty(1)', () => pager.isDirty(1), true);
});

test('tables() lê as colunas de volta do SQL guardado', (t, P) => {
  const pager = emptyFile(P);
  t.do('duas tabelas criadas pelo catálogo de referência', () => {
    const reference = new Catalog(pager);
    reference.createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT, height REAL'), true);
    reference.createTable('note', columns('body TEXT, stars INTEGER'), true);
  });
  const catalog = new P.Catalog(pager);
  t.expect('catalog.tables()', () => catalog.tables(), [
    { name: 'person', root: 2, columns: columns('id INTEGER PRIMARY KEY, name TEXT, height REAL'), strict: true },
    { name: 'note', root: 3, columns: columns('body TEXT, stars INTEGER'), strict: true },
  ]);
  t.expect('catalog.indexes()', () => catalog.indexes(), []);
});

test('Linhas gravadas pelo SQLite: outra grafia, e uma linha sem SQL', (t, P) => {
  const pager = emptyFile(P);
  t.do('página 1 com as linhas que o SQLite grava para uma tabela com coluna UNIQUE e um índice', () => {
    insertRow(pager, 1, 1, ['table', 'Person', 'Person', 2, 'CREATE TABLE "Person" (\n  id INTEGER PRIMARY KEY,\n  name TEXT\n) STRICT']);
    // Um índice automático não tem SQL: o SQLite o cria a partir do UNIQUE.
    insertRow(pager, 1, 2, ['index', 'sqlite_autoindex_Person_1', 'Person', 3, null]);
    insertRow(pager, 1, 3, ['index', 'person_name', 'Person', 4, 'CREATE INDEX person_name ON Person (name)']);
    // Sem STRICT, o SQLite aceita qualquer nome de tipo, e uma coluna sem nenhum.
    insertRow(pager, 1, 4, ['table', 'note', 'note', 5, 'CREATE TABLE note (body varchar(200), stars)']);
  });
  const catalog = new P.Catalog(pager);
  t.expect('catalog.tables()', () => catalog.tables(), [
    { name: 'Person', root: 2, columns: columns('id INTEGER PRIMARY KEY, name TEXT'), strict: true },
    { name: 'note', root: 5, columns: columns('body varchar(200), stars'), strict: false },
  ]);
  t.expect('catalog.indexes()', () => catalog.indexes(), [{ name: 'person_name', table: 'Person', column: 'name', root: 4 }]);
});

test('table(name) não diferencia maiúsculas e recusa nomes que não conhece', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('Person', [id INTEGER PRIMARY KEY], true)", () => catalog.createTable('Person', columns('id INTEGER PRIMARY KEY'), true));
  t.expect("catalog.table('PERSON').name", () => catalog.table('PERSON').name, 'Person');
  t.expect("catalog.table('person').root", () => catalog.table('person').root, 2);
  t.expect("erro de catalog.table('nobody')", () => error(() => catalog.table('nobody')), 'no such table: nobody');
  t.expect("erro de catalog.table('person_x')", () => error(() => catalog.table('person_x')), 'no such table: person_x');
  t.expect("erro de catalog.table('Nobody'), com o nome como foi pedido", () => error(() => catalog.table('Nobody')), 'no such table: Nobody');
  t.expect('o erro é um SQLError', () => {
    try {
      return catalog.table('nobody').name;
    } catch (e) {
      return e instanceof SQLError;
    }
  }, true);
});

test('Tabelas e índices dividem os nomes', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('t', [a TEXT], true), createIndex('t_a', 't', 'a')", () => {
    catalog.createTable('t', columns('a TEXT'), true);
    catalog.createIndex('t_a', 't', 'a');
  });
  t.expect("erro de createTable('T', …)", () => error(() => catalog.createTable('T', columns('b TEXT'), true)), 'table T already exists');
  t.expect("erro de createTable('T_A', …)", () => error(() => catalog.createTable('T_A', columns('b TEXT'), true)), 'table T_A already exists');
  t.expect("erro de createIndex('t', 't', 'a')", () => error(() => catalog.createIndex('t', 't', 'a')), 'index t already exists');
  t.expect('linhas na sqlite_schema, sem mudança', () => schemaRows(pager).length, 2);
  t.expect('versão do esquema, sem mudança', () => cookie(pager), 2);
  t.expect('páginas no arquivo: nada foi alocado', () => pager.pageCount, 3);
  t.do("catalog.createTable('Person', [City TEXT], true)", () => { catalog.createTable('Person', columns('City TEXT'), true); });
  t.expect("erro de createTable('person', …)", () => error(() => catalog.createTable('person', columns('b TEXT'), true)), 'table person already exists');
  t.expect("createIndex('person_city', 'person', 'city'), com os nomes como foram declarados", () => {
    const made = catalog.createIndex('person_city', 'person', 'city');
    return [made.table, made.column];
  }, ['Person', 'City']);
});

test('createIndex põe no índice toda linha que a tabela já tem', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  let made: IndexInfo | null = null;
  t.do("a tabela person(id INTEGER PRIMARY KEY, name TEXT), criada pelo catálogo de referência", () => {
    new Catalog(pager).createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT'), true);
  });
  t.do("inserir as linhas 1 'bia', 2 'caio', 3 'ana', 4 NULL e 5 'ana' com o insertRow de referência", () => {
    // A coluna INTEGER PRIMARY KEY é o rowid, guardada como NULL no registro.
    const names: Value[] = ['bia', 'caio', 'ana', null, 'ana'];
    names.forEach((name, i) => insertRow(pager, 2, i + 1, [null, name]));
  });
  t.do("catalog.createIndex('person_name', 'PERSON', 'NAME')", () => {
    made = catalog.createIndex('person_name', 'PERSON', 'NAME');
  });
  t.expect('o índice que ele devolve', () => made, { name: 'person_name', table: 'person', column: 'name', root: 3 });
  t.expect('tipo da página 3, a raiz do índice', () => kindOf(pager, 3), PageKind.INDEX_LEAF);
  t.expect('chaves do índice, em ordem', () => indexKeys(pager, 3), [[null, 4], ['ana', 3], ['ana', 5], ['bia', 1], ['caio', 2]]);
  t.expect('a linha do índice na sqlite_schema', () => schemaRows(pager)[1], [2, 'index', 'person_name', 'person', 3, 'CREATE INDEX person_name ON person(name)']);
  t.expect('catalog.indexes()', () => catalog.indexes(), [{ name: 'person_name', table: 'person', column: 'name', root: 3 }]);
});

test('createIndex lê as linhas antigas pelo tableRow', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("person(id INTEGER PRIMARY KEY, name TEXT) com as linhas 1 'bia' e 2 'caio', pela referência", () => {
    new Catalog(pager).createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT'), true);
    insertRow(pager, 2, 1, [null, 'bia']);
    insertRow(pager, 2, 2, [null, 'caio']);
  });
  t.do("o addColumn de referência acrescenta 'age INTEGER DEFAULT 30': as linhas 1 e 2 seguem com dois valores", () => addColumn(pager, 'person', 'age INTEGER DEFAULT 30'));
  t.do("inserir a linha 3 [NULL, 'ana', 41] com o insertRow de referência", () => insertRow(pager, 2, 3, [null, 'ana', 41]));
  t.do("catalog.createIndex('person_age', 'person', 'age')", () => catalog.createIndex('person_age', 'person', 'age'));
  t.expect('páginas no arquivo: a raiz do índice é a página 3', () => pager.pageCount, 3);
  t.expect('chaves do índice: as linhas antigas leem o padrão, 30', () => indexKeys(pager, 3), [[30, 1], [30, 2], [41, 3]]);
});

test('createIndex recusa o que não dá para indexar', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('person', [id INTEGER PRIMARY KEY, name TEXT], true)", () => catalog.createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT'), true));
  t.expect("erro de createIndex('i', 'nobody', 'name')", () => error(() => catalog.createIndex('i', 'nobody', 'name')), 'no such table: nobody');
  t.expect("erro de createIndex('i', 'person', 'age')", () => error(() => catalog.createIndex('i', 'person', 'age')), 'no such column: age');
  t.expect("erro de createIndex('i', 'person', 'id')", () => error(() => catalog.createIndex('i', 'person', 'id')), 'id is the rowid: the table is already ordered by it');
  t.expect('páginas no arquivo: nada foi alocado', () => pager.pageCount, 2);
  t.expect('catalog.indexes()', () => catalog.indexes(), []);
});

test('O que o createTable grava, um catálogo novo lê', (t, P) => {
  const pager = emptyFile(P);
  t.do("createTable('event', …) e createIndex('event_kind', …), depois flush()", () => {
    const catalog = new P.Catalog(pager);
    catalog.createTable('event', columns('id INTEGER PRIMARY KEY, kind TEXT, value REAL'), true);
    catalog.createIndex('event_kind', 'event', 'kind');
    pager.flush();
  });
  // Um pager novo sobre o mesmo disco: só vale o que chegou ao arquivo.
  const reopened = new P.Pager(pager.disk, 64);
  const catalog = new P.Catalog(reopened);
  t.expect("catalog.table('event')", () => catalog.table('event'), { name: 'event', root: 2, columns: columns('id INTEGER PRIMARY KEY, kind TEXT, value REAL'), strict: true });
  t.expect('catalog.indexes()', () => catalog.indexes(), [{ name: 'event_kind', table: 'event', column: 'kind', root: 3 }]);
  t.expect('versão do esquema no arquivo', () => cookie(reopened), 2);
});
