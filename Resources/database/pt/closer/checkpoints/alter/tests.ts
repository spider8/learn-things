// Testes do ALTER TABLE. O pager, o catálogo, os cursores, o insertRow e o deleteRow são os de
// referência; a sqlite_schema e as linhas são lidas direto das páginas, nunca pela peça testada.

function emptyFile(): Pager {
  return new Pager(new Disk(), 64);
}

// As colunas de um CREATE TABLE, como o parser as devolve: 'id INTEGER PRIMARY KEY, name TEXT'.
function columns(text: string): Column[] {
  const statement = parse(`CREATE TABLE x (${text})`);
  return statement.kind === 'create-table' ? statement.columns : [];
}

// Uma tabela criada pelo catálogo de referência, com as linhas dadas como registros (NULL na coluna da chave).
function table(pager: Pager, name: string, text: string, rows: Value[][] = []): number {
  const root = new Catalog(pager).createTable(name, columns(text), true).root;
  rows.forEach((values, i) => insertRow(pager, root, i + 1, values));
  return root;
}

// Uma tabela cujo CREATE TABLE fica escrito como o SQLite guardaria, do jeito que foi dado.
function tableWithText(pager: Pager, name: string, sql: string): number {
  const root = pager.allocate();
  root.init(PageKind.TABLE_LEAF);
  pager.markDirty(root);
  const cursor = new Cursor(pager, 1);
  insertRow(pager, 1, cursor.last() ? cursor.rowid() + 1 : 1, ['table', name, name, root.number, sql]);
  return root.number;
}

// Todas as linhas da sqlite_schema, lidas da página 1 com o cursor de referência: [rowid, type, name, tbl_name, rootpage, sql].
function schemaRows(pager: Pager): Value[][] {
  const out: Value[][] = [];
  const cursor = new Cursor(pager, 1);
  for (let ok = cursor.first(); ok; ok = cursor.next()) out.push([cursor.rowid(), ...cursor.record()]);
  return out;
}

// A coluna sql da linha com este nome.
function sqlOf(pager: Pager, name: string): Value {
  return schemaRows(pager).find(r => r[2] === name)?.[5] ?? null;
}

// Todos os registros de uma tabela como estão gravados: [rowid, ...valores], sem padrão nenhum preenchido.
function records(pager: Pager, root: number): Value[][] {
  const out: Value[][] = [];
  const cursor = new Cursor(pager, root);
  for (let ok = cursor.first(); ok && out.length < 5000; ok = cursor.next()) out.push([cursor.rowid(), ...cursor.record()]);
  return out;
}

// Uma consulta rodada pelo SQL pronto sobre estas páginas, como o console rodaria.
function query(pager: Pager, sql: string): Value[][] {
  const statement = parse(sql);
  return statement.kind === 'select' ? runSelect(statement, new Catalog(pager), pager).rows : [];
}

function cookie(pager: Pager): number {
  return getU32(pager.page(1).data, Header.SCHEMA_COOKIE);
}

// As páginas esperando o flush.
function dirtyPages(pager: Pager): number[] {
  const out: number[] = [];
  for (let n = 1; n <= pager.pageCount; n++) if (pager.isDirty(n)) out.push(n);
  return out;
}

function error(action: () => unknown): string | null {
  try {
    action();
    return null;
  } catch (e: any) {
    if (__tests.isMistake(e)) throw e;
    return String(e?.message ?? e);
  }
}

test('RENAME TO renomeia a linha da tabela e põe o nome novo entre aspas', (t, P) => {
  const pager = emptyFile();
  t.do("person(id INTEGER PRIMARY KEY, name TEXT) com 3 linhas, depois flush()", () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT', [[null, 'ana'], [null, 'bia'], [null, 'caio']]);
    pager.flush();
  });
  t.do("renameTable(pager, 'PERSON', 'client')", () => P.renameTable(pager, 'PERSON', 'client'));
  t.expect('as linhas da sqlite_schema', () => schemaRows(pager), [
    [1, 'table', 'client', 'client', 2, 'CREATE TABLE "client"(id INTEGER PRIMARY KEY, name TEXT) STRICT'],
  ]);
  t.expect('versão do esquema', () => cookie(pager), 2);
  t.expect('páginas esperando o flush: só a 1, nenhuma linha foi regravada', () => dirtyPages(pager), [1]);
  t.expect('registros da tabela na página 2', () => records(pager, 2), [[1, null, 'ana'], [2, null, 'bia'], [3, null, 'caio']]);
});

test('O RENAME TO funciona de novo num nome que já está entre aspas', (t, P) => {
  const pager = emptyFile();
  t.do('person(name TEXT)', () => table(pager, 'person', 'name TEXT'));
  t.do("renameTable(pager, 'person', 'client')", () => P.renameTable(pager, 'person', 'client'));
  t.do("renameTable(pager, 'client', 'customer')", () => P.renameTable(pager, 'client', 'customer'));
  t.expect('o CREATE TABLE: um par de aspas só', () => sqlOf(pager, 'customer'), 'CREATE TABLE "customer"(name TEXT) STRICT');
});

test('RENAME TO leva os índices da tabela e mais nada', (t, P) => {
  const pager = emptyFile();
  t.do('as tabelas city(name TEXT, state TEXT) e city_hall(city TEXT), com os índices city_name, city_state e city_hall_city', () => {
    const catalog = new Catalog(pager);
    table(pager, 'city', 'name TEXT, state TEXT', [['Recife', 'PE']]);
    table(pager, 'city_hall', 'city TEXT', [['Recife']]);
    catalog.createIndex('city_name', 'city', 'name');
    catalog.createIndex('city_state', 'city', 'state');
    catalog.createIndex('city_hall_city', 'city_hall', 'city');
  });
  t.do("renameTable(pager, 'city', 'town')", () => P.renameTable(pager, 'city', 'town'));
  t.expect('[name, tbl_name, rootpage, sql] de cada linha', () => schemaRows(pager).map(r => r.slice(2)), [
    ['town', 'town', 2, 'CREATE TABLE "town"(name TEXT, state TEXT) STRICT'],
    ['city_hall', 'city_hall', 3, 'CREATE TABLE city_hall(city TEXT) STRICT'],
    ['city_name', 'town', 4, 'CREATE INDEX city_name ON "town"(name)'],
    ['city_state', 'town', 5, 'CREATE INDEX city_state ON "town"(state)'],
    ['city_hall_city', 'city_hall', 6, 'CREATE INDEX city_hall_city ON city_hall(city)'],
  ]);
  t.expect('versão do esquema: cinco CREATE e um ALTER', () => cookie(pager), 6);
  t.expect("o SQL pronto: SELECT * FROM town WHERE name = 'Recife'", () => query(pager, "SELECT * FROM town WHERE name = 'Recife'"), [['Recife', 'PE']]);
});

test('RENAME TO recusa um nome já usado e não muda nada', (t, P) => {
  const pager = emptyFile();
  t.do('as tabelas a(x TEXT) e b(y TEXT), o índice b_y, depois flush()', () => {
    table(pager, 'a', 'x TEXT');
    table(pager, 'b', 'y TEXT');
    new Catalog(pager).createIndex('b_y', 'b', 'y');
    pager.flush();
  });
  t.expect("erro de renameTable(pager, 'a', 'B')", () => error(() => P.renameTable(pager, 'a', 'B')), 'there is already another table or index with this name: B');
  t.expect("erro de renameTable(pager, 'a', 'b_y')", () => error(() => P.renameTable(pager, 'a', 'b_y')), 'there is already another table or index with this name: b_y');
  t.expect("erro de renameTable(pager, 'a', 'A')", () => error(() => P.renameTable(pager, 'a', 'A')), 'there is already another table or index with this name: A');
  t.expect("erro de renameTable(pager, 'nobody', 'z')", () => error(() => P.renameTable(pager, 'nobody', 'z')), 'no such table: nobody');
  t.expect('versão do esquema, sem mudar', () => cookie(pager), 3);
  t.expect('páginas esperando o flush: nenhuma', () => dirtyPages(pager), []);
});

test('RENAME COLUMN edita um token na tabela e no índice dela', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, nickname TEXT) com 2 linhas, os índices person_name e person_nickname, depois flush()', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, nickname TEXT', [[null, 'ana', 'aninha'], [null, 'bia', null]]);
    new Catalog(pager).createIndex('person_name', 'person', 'name');
    new Catalog(pager).createIndex('person_nickname', 'person', 'nickname');
    pager.flush();
  });
  t.do("renameColumn(pager, 'person', 'NAME', 'full_name')", () => P.renameColumn(pager, 'person', 'NAME', 'full_name'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'person'), 'CREATE TABLE person(id INTEGER PRIMARY KEY, full_name TEXT, nickname TEXT) STRICT');
  t.expect('o CREATE INDEX de person_name', () => sqlOf(pager, 'person_name'), 'CREATE INDEX person_name ON person(full_name)');
  t.expect('o CREATE INDEX de person_nickname, intocado', () => sqlOf(pager, 'person_nickname'), 'CREATE INDEX person_nickname ON person(nickname)');
  t.expect('versão do esquema: três CREATE e um ALTER', () => cookie(pager), 4);
  t.expect('páginas esperando o flush: só a 1', () => dirtyPages(pager), [1]);
  t.expect("o SQL pronto: SELECT full_name FROM person WHERE full_name = 'bia'", () => query(pager, "SELECT full_name FROM person WHERE full_name = 'bia'"), [['bia']]);
});

test('RENAME COLUMN mantém as aspas e põe quando o nome precisa', (t, P) => {
  const pager = emptyFile();
  t.do(`a tabela Person, guardada como 'CREATE TABLE "Person" ("first name" TEXT, last TEXT, age INTEGER) STRICT'`, () => {
    tableWithText(pager, 'Person', 'CREATE TABLE "Person" ("first name" TEXT, last TEXT, age INTEGER) STRICT');
  });
  t.do("renameColumn(pager, 'person', 'first name', 'first')", () => P.renameColumn(pager, 'person', 'first name', 'first'));
  t.expect('o CREATE TABLE: estava entre aspas, continua entre aspas', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, last TEXT, age INTEGER) STRICT');
  t.do("renameColumn(pager, 'person', 'last', 'last name')", () => P.renameColumn(pager, 'person', 'last', 'last name'));
  t.expect('o CREATE TABLE: um nome com espaço precisa de aspas', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, "last name" TEXT, age INTEGER) STRICT');
  t.do("renameColumn(pager, 'person', 'age', 'Age_2')", () => P.renameColumn(pager, 'person', 'age', 'Age_2'));
  t.expect('o CREATE TABLE: um nome simples vai sem aspas', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, "last name" TEXT, Age_2 INTEGER) STRICT');
  t.expect('versão do esquema: três ALTER', () => cookie(pager), 3);
  t.do("renameColumn(pager, 'person', 'Age_2', 'n')", () => P.renameColumn(pager, 'person', 'Age_2', 'n'));
  t.expect('o CREATE TABLE: uma letra só também é um nome simples', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, "last name" TEXT, n INTEGER) STRICT');
});

test('Todo nome que não é simples vai entre aspas, e a tabela guarda o dela', (t, P) => {
  const pager = emptyFile();
  t.do('city(city TEXT, state TEXT, zip TEXT)', () => table(pager, 'city', 'city TEXT, state TEXT, zip TEXT'));
  t.do("renameColumn(pager, 'city', 'city', 'town')", () => P.renameColumn(pager, 'city', 'city', 'town'));
  t.expect('o CREATE TABLE: o primeiro city é a tabela', () => sqlOf(pager, 'city'), 'CREATE TABLE city(town TEXT, state TEXT, zip TEXT) STRICT');
  t.do("renameColumn(pager, 'city', 'state', 'home-state')", () => P.renameColumn(pager, 'city', 'state', 'home-state'));
  t.expect('o CREATE TABLE: um hífen pede aspas', () => sqlOf(pager, 'city'), 'CREATE TABLE city(town TEXT, "home-state" TEXT, zip TEXT) STRICT');
  t.do("renameColumn(pager, 'city', 'zip', '2nd')", () => P.renameColumn(pager, 'city', 'zip', '2nd'));
  t.expect('o CREATE TABLE: um dígito no começo pede aspas', () => sqlOf(pager, 'city'), 'CREATE TABLE city(town TEXT, "home-state" TEXT, "2nd" TEXT) STRICT');
});

test('A página 1 fica suja mesmo quando a linha da tabela está em outra página', (t, P) => {
  const pager = emptyFile();
  t.do('tabelas t1 a t60, com o cookie do esquema em 255, e flush()', () => {
    for (let i = 1; i <= 60; i++) table(pager, `t${i}`, 'name TEXT, city TEXT, state TEXT, country TEXT');
    putU32(pager.page(1).data, Header.SCHEMA_COOKIE, 255);
    pager.markDirty(pager.page(1));
    pager.flush();
  });
  t.do("renameColumn(pager, 't60', 'city', 'town')", () => P.renameColumn(pager, 't60', 'city', 'town'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 't60'), 'CREATE TABLE t60(name TEXT, town TEXT, state TEXT, country TEXT) STRICT');
  t.expect('isDirty(1)', () => pager.isDirty(1), true);
  t.expect('cookie do esquema: 255 e mais um', () => cookie(pager), 256);
});

test('RENAME COLUMN recusa uma coluna desconhecida e um nome que outra coluna tem', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, nickname TEXT), depois flush()', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, nickname TEXT');
    pager.flush();
  });
  t.expect("erro de renameColumn(pager, 'person', 'age', 'years')", () => error(() => P.renameColumn(pager, 'person', 'age', 'years')), 'no such column: age');
  t.expect("erro de renameColumn(pager, 'person', 'name', 'NICKNAME')", () => error(() => P.renameColumn(pager, 'person', 'name', 'NICKNAME')), 'duplicate column name: NICKNAME');
  t.expect("erro de renameColumn(pager, 'people', 'name', 'x')", () => error(() => P.renameColumn(pager, 'people', 'name', 'x')), 'no such table: people');
  t.expect('páginas esperando o flush: nenhuma', () => dirtyPages(pager), []);
  t.do("renameColumn(pager, 'person', 'name', 'Name'): só a caixa muda, e isso pode", () => P.renameColumn(pager, 'person', 'name', 'Name'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'person'), 'CREATE TABLE person(id INTEGER PRIMARY KEY, Name TEXT, nickname TEXT) STRICT');
});

test('ADD COLUMN copia a definição e não toca em linha nenhuma', (t, P) => {
  const pager = emptyFile();
  t.do('note(body TEXT, stars INTEGER) com 300 linhas em várias folhas, depois flush()', () => {
    const rows: Value[][] = [];
    for (let i = 1; i <= 300; i++) rows.push([`note number ${i} `.repeat(3), i % 5]);
    table(pager, 'note', 'body TEXT, stars INTEGER', rows);
    pager.flush();
  });
  t.do("addColumn(pager, 'NOTE', 'done   INTEGER DEFAULT 0')", () => P.addColumn(pager, 'NOTE', 'done   INTEGER DEFAULT 0'));
  t.expect('o CREATE TABLE, com a definição como foi escrita', () => sqlOf(pager, 'note'), 'CREATE TABLE note(body TEXT, stars INTEGER, done   INTEGER DEFAULT 0) STRICT');
  t.expect('páginas esperando o flush: só a 1', () => dirtyPages(pager), [1]);
  t.expect('versão do esquema', () => cookie(pager), 2);
  t.expect('valores no registro da linha 120, como está gravado', () => records(pager, 2)[119].length - 1, 2);
});

test('As linhas antigas leem o DEFAULT que mora no esquema', (t, P) => {
  const pager = emptyFile();
  t.do("item(id INTEGER PRIMARY KEY, name TEXT) com as linhas 1 'pen' e 2 'cup'", () => {
    table(pager, 'item', 'id INTEGER PRIMARY KEY, name TEXT', [[null, 'pen'], [null, 'cup']]);
  });
  t.do("addColumn(pager, 'item', \"tag TEXT DEFAULT 'a, b'\")", () => P.addColumn(pager, 'item', "tag TEXT DEFAULT 'a, b'"));
  t.do("addColumn(pager, 'item', 'price REAL DEFAULT -1.5')", () => P.addColumn(pager, 'item', 'price REAL DEFAULT -1.5'));
  t.do("addColumn(pager, 'item', 'note TEXT')", () => P.addColumn(pager, 'item', 'note TEXT'));
  t.do("inserir a linha 3 [NULL, 'box', 'new', 9.5, 'last'] com o insertRow de referência", () => insertRow(pager, 2, 3, [null, 'box', 'new', 9.5, 'last']));
  t.expect('o CREATE TABLE: a vírgula dentro do texto não é coluna', () => sqlOf(pager, 'item'),
    "CREATE TABLE item(id INTEGER PRIMARY KEY, name TEXT, tag TEXT DEFAULT 'a, b', price REAL DEFAULT -1.5, note TEXT) STRICT");
  t.expect('os registros como estão gravados', () => records(pager, 2), [[1, null, 'pen'], [2, null, 'cup'], [3, null, 'box', 'new', 9.5, 'last']]);
  t.expect('o SQL pronto: SELECT * FROM item', () => query(pager, 'SELECT * FROM item'), [
    [1, 'pen', 'a, b', -1.5, null], [2, 'cup', 'a, b', -1.5, null], [3, 'box', 'new', 9.5, 'last'],
  ]);
});

test('ADD COLUMN recusa uma chave, um nome repetido e um DEFAULT de outro tipo', (t, P) => {
  const pager = emptyFile();
  t.do("item(name TEXT, stars INTEGER) com uma linha, depois flush()", () => {
    table(pager, 'item', 'name TEXT, stars INTEGER', [['pen', 3]]);
    pager.flush();
  });
  t.expect("erro de addColumn(pager, 'item', 'id INTEGER PRIMARY KEY')", () => error(() => P.addColumn(pager, 'item', 'id INTEGER PRIMARY KEY')), 'Cannot add a PRIMARY KEY column');
  t.expect("erro de addColumn(pager, 'item', 'STARS REAL')", () => error(() => P.addColumn(pager, 'item', 'STARS REAL')), 'duplicate column name: STARS');
  t.expect("erro de addColumn(pager, 'item', \"size INTEGER DEFAULT 'big'\")", () => error(() => P.addColumn(pager, 'item', "size INTEGER DEFAULT 'big'")), 'type mismatch on DEFAULT');
  t.expect("erro de addColumn(pager, 'item', \"size INTEGER DEFAULT ''\")", () => error(() => P.addColumn(pager, 'item', "size INTEGER DEFAULT ''")), 'type mismatch on DEFAULT');
  t.expect("erro de addColumn(pager, 'item', 'size INTEGER DEFAULT 1.5')", () => error(() => P.addColumn(pager, 'item', 'size INTEGER DEFAULT 1.5')), 'type mismatch on DEFAULT');
  t.expect("erro de addColumn(pager, 'item', \"rate REAL DEFAULT 'n/a'\")", () => error(() => P.addColumn(pager, 'item', "rate REAL DEFAULT 'n/a'")), 'type mismatch on DEFAULT');
  t.expect("erro de addColumn(pager, 'items', 'x TEXT')", () => error(() => P.addColumn(pager, 'items', 'x TEXT')), 'no such table: items');
  t.expect('versão do esquema, sem mudar', () => cookie(pager), 1);
  t.expect('páginas esperando o flush: nenhuma', () => dirtyPages(pager), []);
  t.expect("erro de addColumn(pager, 'item', \"stars INTEGER DEFAULT 'x'\"): o nome é conferido primeiro", () => error(() => P.addColumn(pager, 'item', "stars INTEGER DEFAULT 'x'")), 'duplicate column name: stars');
});

test('O DEFAULT é convertido como um valor inserido, e só o STRICT o recusa', (t, P) => {
  const pager = emptyFile();
  t.do("item(name TEXT, stars INTEGER) STRICT com uma linha 'pen', 3", () => table(pager, 'item', 'name TEXT, stars INTEGER', [['pen', 3]]));
  t.do("addColumn(pager, 'item', 'label TEXT DEFAULT 3'): 3 vira '3'", () => P.addColumn(pager, 'item', 'label TEXT DEFAULT 3'));
  t.do("addColumn(pager, 'item', \"size INTEGER DEFAULT ' 8 '\"): ' 8 ' vira 8", () => P.addColumn(pager, 'item', "size INTEGER DEFAULT ' 8 '"));
  t.expect('o SQL pronto: SELECT * FROM item', () => query(pager, 'SELECT * FROM item'), [['pen', 3, '3', 8]]);
  t.do("note(body, n INTEGER), sem STRICT, com uma linha 'hi', 1", () => {
    const root = tableWithText(pager, 'note', 'CREATE TABLE note(body, n INTEGER)');
    insertRow(pager, root, 1, ['hi', 1]);
  });
  t.do("addColumn(pager, 'note', \"size INTEGER DEFAULT 'big'\"): sem STRICT, nada é recusado", () => P.addColumn(pager, 'note', "size INTEGER DEFAULT 'big'"));
  t.do("addColumn(pager, 'note', \"price NUMERIC DEFAULT '3.50'\")", () => P.addColumn(pager, 'note', "price NUMERIC DEFAULT '3.50'"));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'note'), "CREATE TABLE note(body, n INTEGER, size INTEGER DEFAULT 'big', price NUMERIC DEFAULT '3.50')");
  t.expect('o SQL pronto: SELECT * FROM note', () => query(pager, 'SELECT * FROM note'), [['hi', 1, 'big', 3.5]]);
});

test('Uma tabela vazia aceita qualquer DEFAULT, como no SQLite', (t, P) => {
  const pager = emptyFile();
  t.do('item(name TEXT) sem linhas', () => table(pager, 'item', 'name TEXT'));
  t.do("addColumn(pager, 'item', \"size INTEGER DEFAULT 'big'\"): nenhuma linha antiga vai ler", () => P.addColumn(pager, 'item', "size INTEGER DEFAULT 'big'"));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'item'), "CREATE TABLE item(name TEXT, size INTEGER DEFAULT 'big') STRICT");
  t.expect('versão do esquema', () => cookie(pager), 2);
});

test('DROP COLUMN regrava cada linha sem o valor', (t, P) => {
  const pager = emptyFile();
  const rows: Value[][] = [];
  for (let i = 1; i <= 200; i++) rows.push([null, `name ${i}`, `city ${i % 7}`, 20 + (i % 50)]);
  let rewritten: unknown = null;
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER) com 200 linhas e o índice person_age', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER', rows);
    new Catalog(pager).createIndex('person_age', 'person', 'age');
  });
  t.do("dropColumn(pager, 'person', 'CITY')", () => (rewritten = P.dropColumn(pager, 'person', 'CITY')));
  t.expect('o que ele devolve: linhas regravadas', () => rewritten, 200);
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'person'), 'CREATE TABLE person(id INTEGER PRIMARY KEY, name TEXT, age INTEGER) STRICT');
  t.expect('versão do esquema: dois CREATE e um ALTER', () => cookie(pager), 3);
  t.expect('registros 1, 2 e 200, como estão gravados', () => [0, 1, 199].map(i => records(pager, 2)[i]), [[1, null, 'name 1', 21], [2, null, 'name 2', 22], [200, null, 'name 200', 20]]);
  t.expect('linhas na tabela', () => records(pager, 2).length, 200);
  t.expect('o SQL pronto: SELECT * FROM person WHERE age = 69', () => query(pager, 'SELECT * FROM person WHERE age = 69'), [[49, 'name 49', 69], [99, 'name 99', 69], [149, 'name 149', 69], [199, 'name 199', 69]]);
});

test('DROP COLUMN leva a vírgula que ligava a definição', (t, P) => {
  const pager = emptyFile();
  t.do("t(a TEXT, b TEXT DEFAULT 'x, y', c TEXT, d TEXT) com uma linha", () => {
    tableWithText(pager, 't', "CREATE TABLE t(a TEXT, b TEXT DEFAULT 'x, y', c TEXT, d TEXT) STRICT");
    insertRow(pager, 2, 1, ['1', '2', '3', '4']);
  });
  t.do("dropColumn(pager, 't', 'a'): a primeira coluna leva a vírgula de depois", () => P.dropColumn(pager, 't', 'a'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 't'), "CREATE TABLE t(b TEXT DEFAULT 'x, y', c TEXT, d TEXT) STRICT");
  t.do("dropColumn(pager, 't', 'c'): as outras levam a vírgula de antes", () => P.dropColumn(pager, 't', 'c'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 't'), "CREATE TABLE t(b TEXT DEFAULT 'x, y', d TEXT) STRICT");
  t.do("dropColumn(pager, 't', 'd')", () => P.dropColumn(pager, 't', 'd'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 't'), "CREATE TABLE t(b TEXT DEFAULT 'x, y') STRICT");
  t.expect('o registro da linha 1', () => records(pager, 2), [[1, '2']]);
});

test('O DROP COLUMN lê todas as linhas antes de mudar a primeira', (t, P) => {
  const pager = emptyFile();
  let rewritten: unknown = null;
  t.do('album(name TEXT, photo TEXT) com 5 linhas, cada photo de 3.000 bytes: uma linha em cada folha', () => {
    table(pager, 'album', 'name TEXT, photo TEXT', ['ana', 'bia', 'caio', 'dora', 'eva'].map(name => [name, '*'.repeat(3000)]));
  });
  t.do("dropColumn(pager, 'album', 'photo'): agora as 5 linhas cabem numa folha", () => (rewritten = P.dropColumn(pager, 'album', 'photo')));
  t.expect('o que ela devolve: linhas reescritas', () => rewritten, 5);
  t.expect('os registros como gravados', () => records(pager, 2), [[1, 'ana'], [2, 'bia'], [3, 'caio'], [4, 'dora'], [5, 'eva']]);
});

test('DROP COLUMN deixa em paz a linha que termina antes da coluna', (t, P) => {
  const pager = emptyFile();
  let rewritten: unknown = null;
  t.do("item(id INTEGER PRIMARY KEY, name TEXT) com as linhas 1 'pen' e 2 'cup', depois o addColumn de referência: 'color TEXT', 'size INTEGER'", () => {
    table(pager, 'item', 'id INTEGER PRIMARY KEY, name TEXT', [[null, 'pen'], [null, 'cup']]);
    addColumn(pager, 'item', 'color TEXT');
    addColumn(pager, 'item', 'size INTEGER');
  });
  t.do("inserir a linha 3 [NULL, 'box', 'red', 4] com o insertRow de referência", () => insertRow(pager, 2, 3, [null, 'box', 'red', 4]));
  t.do("dropColumn(pager, 'item', 'color')", () => (rewritten = P.dropColumn(pager, 'item', 'color')));
  t.expect('o que ele devolve: linhas regravadas', () => rewritten, 1);
  t.expect('os registros como estão gravados: 1 e 2 nunca tiveram cor', () => records(pager, 2), [[1, null, 'pen'], [2, null, 'cup'], [3, null, 'box', 4]]);
  t.expect('o SQL pronto: SELECT * FROM item', () => query(pager, 'SELECT * FROM item'), [[1, 'pen', null], [2, 'cup', null], [3, 'box', 4]]);
});

test('DROP COLUMN recusa a chave, a última coluna e uma coluna com índice', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, city TEXT) com o índice person_city, solo(x TEXT), uma linha cada, depois flush()', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, city TEXT', [[null, 'ana', 'Natal']]);
    table(pager, 'solo', 'x TEXT', [['only']]);
    new Catalog(pager).createIndex('person_city', 'person', 'city');
    pager.flush();
  });
  t.expect("erro de dropColumn(pager, 'person', 'id')", () => error(() => P.dropColumn(pager, 'person', 'id')), 'cannot drop PRIMARY KEY column: "id"');
  t.expect("erro de dropColumn(pager, 'solo', 'X')", () => error(() => P.dropColumn(pager, 'solo', 'X')), 'cannot drop column "x": no other columns exist');
  t.expect("erro de dropColumn(pager, 'person', 'city')", () => error(() => P.dropColumn(pager, 'person', 'city')), 'error in index person_city after drop column: no such column: city');
  t.expect("erro de dropColumn(pager, 'person', 'age')", () => error(() => P.dropColumn(pager, 'person', 'age')), 'no such column: age');
  t.expect('versão do esquema, sem mudar', () => cookie(pager), 3);
  t.expect('páginas esperando o flush: nenhuma', () => dirtyPages(pager), []);
  t.do('only_key(id INTEGER PRIMARY KEY), e flush()', () => {
    table(pager, 'only_key', 'id INTEGER PRIMARY KEY');
    pager.flush();
  });
  t.expect("erro de dropColumn(pager, 'only_key', 'id'): a chave é conferida primeiro", () => error(() => P.dropColumn(pager, 'only_key', 'id')), 'cannot drop PRIMARY KEY column: "id"');
});

test('Uma vírgula dentro dos parênteses de um tipo não termina a definição', (t, P) => {
  const pager = emptyFile();
  t.do("book(id INTEGER PRIMARY KEY, price DECIMAL(10, 2), title TEXT) com uma linha", () => {
    tableWithText(pager, 'book', 'CREATE TABLE book(id INTEGER PRIMARY KEY, price DECIMAL(10, 2), title TEXT)');
    insertRow(pager, 2, 1, [null, 9.5, 'sql']);
  });
  t.do("addColumn(pager, 'book', 'tax DECIMAL(4, 1) DEFAULT 0')", () => P.addColumn(pager, 'book', 'tax DECIMAL(4, 1) DEFAULT 0'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'book'), 'CREATE TABLE book(id INTEGER PRIMARY KEY, price DECIMAL(10, 2), title TEXT, tax DECIMAL(4, 1) DEFAULT 0)');
  t.do("dropColumn(pager, 'book', 'price')", () => P.dropColumn(pager, 'book', 'price'));
  t.expect('o CREATE TABLE', () => sqlOf(pager, 'book'), 'CREATE TABLE book(id INTEGER PRIMARY KEY, title TEXT, tax DECIMAL(4, 1) DEFAULT 0)');
  t.expect('o registro da linha 1', () => records(pager, 2), [[1, null, 'sql']]);
});

test('Um índice que escreve a coluna com outra caixa também conta', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, city TEXT) e o índice CREATE INDEX person_city ON PERSON(CITY), como o SQLite guarda', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, city TEXT', [[null, 'Natal']]);
    const root = pager.allocate();
    root.init(PageKind.INDEX_LEAF);
    pager.markDirty(root);
    indexInsert(pager, root.number, ['Natal', 1]);
    insertRow(pager, 1, 2, ['index', 'person_city', 'person', root.number, 'CREATE INDEX person_city ON PERSON(CITY)']);
  });
  t.expect("erro de dropColumn(pager, 'person', 'city')", () => error(() => P.dropColumn(pager, 'person', 'city')), 'error in index person_city after drop column: no such column: city');
  t.do("renameColumn(pager, 'person', 'city', 'town')", () => P.renameColumn(pager, 'person', 'city', 'town'));
  t.expect('o CREATE INDEX de person_city', () => sqlOf(pager, 'person_city'), 'CREATE INDEX person_city ON PERSON(town)');
});

test('Um índice de outra tabela numa coluna de mesmo nome fica de fora', (t, P) => {
  const pager = emptyFile();
  t.do('person(name TEXT, nickname TEXT, kind TEXT) e pet(name TEXT, kind TEXT), com os índices person_nickname, pet_name, pet_kind e person_name', () => {
    table(pager, 'person', 'name TEXT, nickname TEXT, kind TEXT', [['ana', 'aninha', 'a']]);
    table(pager, 'pet', 'name TEXT, kind TEXT', [['rex', 'dog']]);
    const catalog = new Catalog(pager);
    catalog.createIndex('person_nickname', 'person', 'nickname');
    catalog.createIndex('pet_name', 'pet', 'name');
    catalog.createIndex('pet_kind', 'pet', 'kind');
    catalog.createIndex('person_name', 'person', 'name');
  });
  t.do("renameColumn(pager, 'person', 'name', 'full_name')", () => P.renameColumn(pager, 'person', 'name', 'full_name'));
  t.expect('o CREATE INDEX de person_name', () => sqlOf(pager, 'person_name'), 'CREATE INDEX person_name ON person(full_name)');
  t.expect('o CREATE INDEX de pet_name, intocado', () => sqlOf(pager, 'pet_name'), 'CREATE INDEX pet_name ON pet(name)');
  t.expect("dropColumn(pager, 'person', 'kind'): linhas regravadas", () => P.dropColumn(pager, 'person', 'kind'), 1);
});

test('RENAME TO acha o ON de um índice em qualquer caixa', (t, P) => {
  const pager = emptyFile();
  t.do('person(name TEXT) e o índice CREATE INDEX person_name on person(name), como o SQLite guarda', () => {
    table(pager, 'person', 'name TEXT', [['ana']]);
    const root = pager.allocate();
    root.init(PageKind.INDEX_LEAF);
    pager.markDirty(root);
    indexInsert(pager, root.number, ['ana', 1]);
    insertRow(pager, 1, 2, ['index', 'person_name', 'person', root.number, 'CREATE INDEX person_name on person(name)']);
  });
  t.do("renameTable(pager, 'person', 'client')", () => P.renameTable(pager, 'person', 'client'));
  t.expect('o CREATE INDEX de person_name', () => sqlOf(pager, 'person_name'), 'CREATE INDEX person_name on "client"(name)');
});
