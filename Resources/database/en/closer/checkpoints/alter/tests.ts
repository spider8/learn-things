// ALTER TABLE tests. The pager, the catalog, the cursors, insertRow and deleteRow are the reference
// ones; sqlite_schema and the rows are read straight from the pages, never through the piece being
// tested.

function emptyFile(): Pager {
  return new Pager(new Disk(), 64);
}

// The columns of a CREATE TABLE, as the parser gives them: 'id INTEGER PRIMARY KEY, name TEXT'.
function columns(text: string): Column[] {
  const statement = parse(`CREATE TABLE x (${text})`);
  return statement.kind === 'create-table' ? statement.columns : [];
}

// A table made by the reference catalog, with rows given as records (NULL in the key column).
function table(pager: Pager, name: string, text: string, rows: Value[][] = []): number {
  const root = new Catalog(pager).createTable(name, columns(text), true).root;
  rows.forEach((values, i) => insertRow(pager, root, i + 1, values));
  return root;
}

// A table whose CREATE TABLE text is written as SQLite would keep it, spelled as given.
function tableWithText(pager: Pager, name: string, sql: string): number {
  const root = pager.allocate();
  root.init(PageKind.TABLE_LEAF);
  pager.markDirty(root);
  const cursor = new Cursor(pager, 1);
  insertRow(pager, 1, cursor.last() ? cursor.rowid() + 1 : 1, ['table', name, name, root.number, sql]);
  return root.number;
}

// Every row of sqlite_schema, read from page 1 with the reference cursor: [rowid, type, name, tbl_name, rootpage, sql].
function schemaRows(pager: Pager): Value[][] {
  const out: Value[][] = [];
  const cursor = new Cursor(pager, 1);
  for (let ok = cursor.first(); ok; ok = cursor.next()) out.push([cursor.rowid(), ...cursor.record()]);
  return out;
}

// The sql column of the row with this name.
function sqlOf(pager: Pager, name: string): Value {
  return schemaRows(pager).find(r => r[2] === name)?.[5] ?? null;
}

// Every record of a table as stored: [rowid, ...values], with no default filled in.
function records(pager: Pager, root: number): Value[][] {
  const out: Value[][] = [];
  const cursor = new Cursor(pager, root);
  for (let ok = cursor.first(); ok && out.length < 5000; ok = cursor.next()) out.push([cursor.rowid(), ...cursor.record()]);
  return out;
}

// A query run by the ready SQL on these pages, as the console would run it.
function query(pager: Pager, sql: string): Value[][] {
  const statement = parse(sql);
  return statement.kind === 'select' ? runSelect(statement, new Catalog(pager), pager).rows : [];
}

function cookie(pager: Pager): number {
  return getU32(pager.page(1).data, Header.SCHEMA_COOKIE);
}

// The pages waiting for the flush.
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

test('RENAME TO renames the table row and quotes the new name', (t, P) => {
  const pager = emptyFile();
  t.do("person(id INTEGER PRIMARY KEY, name TEXT) with 3 rows, then flush()", () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT', [[null, 'ana'], [null, 'bia'], [null, 'caio']]);
    pager.flush();
  });
  t.do("renameTable(pager, 'PERSON', 'client')", () => P.renameTable(pager, 'PERSON', 'client'));
  t.expect('the rows of sqlite_schema', () => schemaRows(pager), [
    [1, 'table', 'client', 'client', 2, 'CREATE TABLE "client"(id INTEGER PRIMARY KEY, name TEXT) STRICT'],
  ]);
  t.expect('schema cookie', () => cookie(pager), 2);
  t.expect('pages waiting for the flush: only page 1, no row was rewritten', () => dirtyPages(pager), [1]);
  t.expect('records of the table on page 2', () => records(pager, 2), [[1, null, 'ana'], [2, null, 'bia'], [3, null, 'caio']]);
});

test('RENAME TO works again on a name already in quotes', (t, P) => {
  const pager = emptyFile();
  t.do('person(name TEXT)', () => table(pager, 'person', 'name TEXT'));
  t.do("renameTable(pager, 'person', 'client')", () => P.renameTable(pager, 'person', 'client'));
  t.do("renameTable(pager, 'client', 'customer')", () => P.renameTable(pager, 'client', 'customer'));
  t.expect('the CREATE TABLE: one pair of quotes', () => sqlOf(pager, 'customer'), 'CREATE TABLE "customer"(name TEXT) STRICT');
});

test('RENAME TO moves the indexes of the table and nothing else', (t, P) => {
  const pager = emptyFile();
  t.do('tables city(name TEXT, state TEXT) and city_hall(city TEXT), with the indexes city_name, city_state and city_hall_city', () => {
    const catalog = new Catalog(pager);
    table(pager, 'city', 'name TEXT, state TEXT', [['Recife', 'PE']]);
    table(pager, 'city_hall', 'city TEXT', [['Recife']]);
    catalog.createIndex('city_name', 'city', 'name');
    catalog.createIndex('city_state', 'city', 'state');
    catalog.createIndex('city_hall_city', 'city_hall', 'city');
  });
  t.do("renameTable(pager, 'city', 'town')", () => P.renameTable(pager, 'city', 'town'));
  t.expect('[name, tbl_name, rootpage, sql] of each row', () => schemaRows(pager).map(r => r.slice(2)), [
    ['town', 'town', 2, 'CREATE TABLE "town"(name TEXT, state TEXT) STRICT'],
    ['city_hall', 'city_hall', 3, 'CREATE TABLE city_hall(city TEXT) STRICT'],
    ['city_name', 'town', 4, 'CREATE INDEX city_name ON "town"(name)'],
    ['city_state', 'town', 5, 'CREATE INDEX city_state ON "town"(state)'],
    ['city_hall_city', 'city_hall', 6, 'CREATE INDEX city_hall_city ON city_hall(city)'],
  ]);
  t.expect('schema cookie: five creates and one ALTER', () => cookie(pager), 6);
  t.expect("the ready SQL: SELECT * FROM town WHERE name = 'Recife'", () => query(pager, "SELECT * FROM town WHERE name = 'Recife'"), [['Recife', 'PE']]);
});

test('RENAME TO refuses a name that is taken and changes nothing', (t, P) => {
  const pager = emptyFile();
  t.do('tables a(x TEXT) and b(y TEXT), the index b_y, then flush()', () => {
    table(pager, 'a', 'x TEXT');
    table(pager, 'b', 'y TEXT');
    new Catalog(pager).createIndex('b_y', 'b', 'y');
    pager.flush();
  });
  t.expect("error of renameTable(pager, 'a', 'B')", () => error(() => P.renameTable(pager, 'a', 'B')), 'there is already another table or index with this name: B');
  t.expect("error of renameTable(pager, 'a', 'b_y')", () => error(() => P.renameTable(pager, 'a', 'b_y')), 'there is already another table or index with this name: b_y');
  t.expect("error of renameTable(pager, 'a', 'A')", () => error(() => P.renameTable(pager, 'a', 'A')), 'there is already another table or index with this name: A');
  t.expect("error of renameTable(pager, 'nobody', 'z')", () => error(() => P.renameTable(pager, 'nobody', 'z')), 'no such table: nobody');
  t.expect('schema cookie, unchanged', () => cookie(pager), 3);
  t.expect('pages waiting for the flush: none', () => dirtyPages(pager), []);
});

test('RENAME COLUMN edits one token in the table and in its index', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, nickname TEXT) with 2 rows, the indexes person_name and person_nickname, then flush()', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, nickname TEXT', [[null, 'ana', 'aninha'], [null, 'bia', null]]);
    new Catalog(pager).createIndex('person_name', 'person', 'name');
    new Catalog(pager).createIndex('person_nickname', 'person', 'nickname');
    pager.flush();
  });
  t.do("renameColumn(pager, 'person', 'NAME', 'full_name')", () => P.renameColumn(pager, 'person', 'NAME', 'full_name'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'person'), 'CREATE TABLE person(id INTEGER PRIMARY KEY, full_name TEXT, nickname TEXT) STRICT');
  t.expect('the CREATE INDEX of person_name', () => sqlOf(pager, 'person_name'), 'CREATE INDEX person_name ON person(full_name)');
  t.expect('the CREATE INDEX of person_nickname, untouched', () => sqlOf(pager, 'person_nickname'), 'CREATE INDEX person_nickname ON person(nickname)');
  t.expect('schema cookie: three creates and one ALTER', () => cookie(pager), 4);
  t.expect('pages waiting for the flush: only page 1', () => dirtyPages(pager), [1]);
  t.expect("the ready SQL: SELECT full_name FROM person WHERE full_name = 'bia'", () => query(pager, "SELECT full_name FROM person WHERE full_name = 'bia'"), [['bia']]);
});

test('RENAME COLUMN keeps the quotes and adds them when the name needs them', (t, P) => {
  const pager = emptyFile();
  t.do(`the table Person, kept as 'CREATE TABLE "Person" ("first name" TEXT, last TEXT, age INTEGER) STRICT'`, () => {
    tableWithText(pager, 'Person', 'CREATE TABLE "Person" ("first name" TEXT, last TEXT, age INTEGER) STRICT');
  });
  t.do("renameColumn(pager, 'person', 'first name', 'first')", () => P.renameColumn(pager, 'person', 'first name', 'first'));
  t.expect('the CREATE TABLE: it was quoted, it stays quoted', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, last TEXT, age INTEGER) STRICT');
  t.do("renameColumn(pager, 'person', 'last', 'last name')", () => P.renameColumn(pager, 'person', 'last', 'last name'));
  t.expect('the CREATE TABLE: a name with a space needs quotes', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, "last name" TEXT, age INTEGER) STRICT');
  t.do("renameColumn(pager, 'person', 'age', 'Age_2')", () => P.renameColumn(pager, 'person', 'age', 'Age_2'));
  t.expect('the CREATE TABLE: a plain name goes bare', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, "last name" TEXT, Age_2 INTEGER) STRICT');
  t.expect('schema cookie: three ALTERs', () => cookie(pager), 3);
  t.do("renameColumn(pager, 'person', 'Age_2', 'n')", () => P.renameColumn(pager, 'person', 'Age_2', 'n'));
  t.expect('the CREATE TABLE: one letter is plain too', () => sqlOf(pager, 'Person'), 'CREATE TABLE "Person" ("first" TEXT, "last name" TEXT, n INTEGER) STRICT');
});

test('Any name that is not plain goes in quotes, and the table keeps its name', (t, P) => {
  const pager = emptyFile();
  t.do('city(city TEXT, state TEXT, zip TEXT)', () => table(pager, 'city', 'city TEXT, state TEXT, zip TEXT'));
  t.do("renameColumn(pager, 'city', 'city', 'town')", () => P.renameColumn(pager, 'city', 'city', 'town'));
  t.expect('the CREATE TABLE: the first city is the table', () => sqlOf(pager, 'city'), 'CREATE TABLE city(town TEXT, state TEXT, zip TEXT) STRICT');
  t.do("renameColumn(pager, 'city', 'state', 'home-state')", () => P.renameColumn(pager, 'city', 'state', 'home-state'));
  t.expect('the CREATE TABLE: a hyphen needs quotes', () => sqlOf(pager, 'city'), 'CREATE TABLE city(town TEXT, "home-state" TEXT, zip TEXT) STRICT');
  t.do("renameColumn(pager, 'city', 'zip', '2nd')", () => P.renameColumn(pager, 'city', 'zip', '2nd'));
  t.expect('the CREATE TABLE: a digit at the start needs quotes', () => sqlOf(pager, 'city'), 'CREATE TABLE city(town TEXT, "home-state" TEXT, "2nd" TEXT) STRICT');
});

test('Page 1 gets dirty even when the row of the table is on another page', (t, P) => {
  const pager = emptyFile();
  t.do('tables t1 to t60, with the schema cookie at 255, then flush()', () => {
    for (let i = 1; i <= 60; i++) table(pager, `t${i}`, 'name TEXT, city TEXT, state TEXT, country TEXT');
    putU32(pager.page(1).data, Header.SCHEMA_COOKIE, 255);
    pager.markDirty(pager.page(1));
    pager.flush();
  });
  t.do("renameColumn(pager, 't60', 'city', 'town')", () => P.renameColumn(pager, 't60', 'city', 'town'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 't60'), 'CREATE TABLE t60(name TEXT, town TEXT, state TEXT, country TEXT) STRICT');
  t.expect('isDirty(1)', () => pager.isDirty(1), true);
  t.expect('schema cookie: 255 and one more', () => cookie(pager), 256);
});

test('RENAME COLUMN refuses an unknown column and a name another column has', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, nickname TEXT), then flush()', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, nickname TEXT');
    pager.flush();
  });
  t.expect("error of renameColumn(pager, 'person', 'age', 'years')", () => error(() => P.renameColumn(pager, 'person', 'age', 'years')), 'no such column: age');
  t.expect("error of renameColumn(pager, 'person', 'name', 'NICKNAME')", () => error(() => P.renameColumn(pager, 'person', 'name', 'NICKNAME')), 'duplicate column name: NICKNAME');
  t.expect("error of renameColumn(pager, 'people', 'name', 'x')", () => error(() => P.renameColumn(pager, 'people', 'name', 'x')), 'no such table: people');
  t.expect('pages waiting for the flush: none', () => dirtyPages(pager), []);
  t.do("renameColumn(pager, 'person', 'name', 'Name'): only the case changes, which is allowed", () => P.renameColumn(pager, 'person', 'name', 'Name'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'person'), 'CREATE TABLE person(id INTEGER PRIMARY KEY, Name TEXT, nickname TEXT) STRICT');
});

test('ADD COLUMN copies the definition and touches no row', (t, P) => {
  const pager = emptyFile();
  t.do('note(body TEXT, stars INTEGER) with 300 rows over several leaves, then flush()', () => {
    const rows: Value[][] = [];
    for (let i = 1; i <= 300; i++) rows.push([`note number ${i} `.repeat(3), i % 5]);
    table(pager, 'note', 'body TEXT, stars INTEGER', rows);
    pager.flush();
  });
  t.do("addColumn(pager, 'NOTE', 'done   INTEGER DEFAULT 0')", () => P.addColumn(pager, 'NOTE', 'done   INTEGER DEFAULT 0'));
  t.expect('the CREATE TABLE, with the definition as it was written', () => sqlOf(pager, 'note'), 'CREATE TABLE note(body TEXT, stars INTEGER, done   INTEGER DEFAULT 0) STRICT');
  t.expect('pages waiting for the flush: only page 1', () => dirtyPages(pager), [1]);
  t.expect('schema cookie', () => cookie(pager), 2);
  t.expect('values in the record of row 120, as stored', () => records(pager, 2)[119].length - 1, 2);
});

test('Old rows read the DEFAULT that lives in the schema', (t, P) => {
  const pager = emptyFile();
  t.do("item(id INTEGER PRIMARY KEY, name TEXT) with rows 1 'pen' and 2 'cup'", () => {
    table(pager, 'item', 'id INTEGER PRIMARY KEY, name TEXT', [[null, 'pen'], [null, 'cup']]);
  });
  t.do("addColumn(pager, 'item', \"tag TEXT DEFAULT 'a, b'\")", () => P.addColumn(pager, 'item', "tag TEXT DEFAULT 'a, b'"));
  t.do("addColumn(pager, 'item', 'price REAL DEFAULT -1.5')", () => P.addColumn(pager, 'item', 'price REAL DEFAULT -1.5'));
  t.do("addColumn(pager, 'item', 'note TEXT')", () => P.addColumn(pager, 'item', 'note TEXT'));
  t.do("insert row 3 [NULL, 'box', 'new', 9.5, 'last'] with the reference insertRow", () => insertRow(pager, 2, 3, [null, 'box', 'new', 9.5, 'last']));
  t.expect('the CREATE TABLE: the comma inside the text is not a column', () => sqlOf(pager, 'item'),
    "CREATE TABLE item(id INTEGER PRIMARY KEY, name TEXT, tag TEXT DEFAULT 'a, b', price REAL DEFAULT -1.5, note TEXT) STRICT");
  t.expect('the records as stored', () => records(pager, 2), [[1, null, 'pen'], [2, null, 'cup'], [3, null, 'box', 'new', 9.5, 'last']]);
  t.expect('the ready SQL: SELECT * FROM item', () => query(pager, 'SELECT * FROM item'), [
    [1, 'pen', 'a, b', -1.5, null], [2, 'cup', 'a, b', -1.5, null], [3, 'box', 'new', 9.5, 'last'],
  ]);
});

test('ADD COLUMN refuses a key, a repeated name and a DEFAULT of another type', (t, P) => {
  const pager = emptyFile();
  t.do("item(name TEXT, stars INTEGER) with one row, then flush()", () => {
    table(pager, 'item', 'name TEXT, stars INTEGER', [['pen', 3]]);
    pager.flush();
  });
  t.expect("error of addColumn(pager, 'item', 'id INTEGER PRIMARY KEY')", () => error(() => P.addColumn(pager, 'item', 'id INTEGER PRIMARY KEY')), 'Cannot add a PRIMARY KEY column');
  t.expect("error of addColumn(pager, 'item', 'STARS REAL')", () => error(() => P.addColumn(pager, 'item', 'STARS REAL')), 'duplicate column name: STARS');
  t.expect("error of addColumn(pager, 'item', \"size INTEGER DEFAULT 'big'\")", () => error(() => P.addColumn(pager, 'item', "size INTEGER DEFAULT 'big'")), 'type mismatch on DEFAULT');
  t.expect("error of addColumn(pager, 'item', \"size INTEGER DEFAULT ''\")", () => error(() => P.addColumn(pager, 'item', "size INTEGER DEFAULT ''")), 'type mismatch on DEFAULT');
  t.expect("error of addColumn(pager, 'item', 'size INTEGER DEFAULT 1.5')", () => error(() => P.addColumn(pager, 'item', 'size INTEGER DEFAULT 1.5')), 'type mismatch on DEFAULT');
  t.expect("error of addColumn(pager, 'item', \"rate REAL DEFAULT 'n/a'\")", () => error(() => P.addColumn(pager, 'item', "rate REAL DEFAULT 'n/a'")), 'type mismatch on DEFAULT');
  t.expect("error of addColumn(pager, 'items', 'x TEXT')", () => error(() => P.addColumn(pager, 'items', 'x TEXT')), 'no such table: items');
  t.expect('schema cookie, unchanged', () => cookie(pager), 1);
  t.expect('pages waiting for the flush: none', () => dirtyPages(pager), []);
  t.expect("error of addColumn(pager, 'item', \"stars INTEGER DEFAULT 'x'\"): the name is checked first", () => error(() => P.addColumn(pager, 'item', "stars INTEGER DEFAULT 'x'")), 'duplicate column name: stars');
});

test('The DEFAULT is converted like an inserted value, and only STRICT refuses it', (t, P) => {
  const pager = emptyFile();
  t.do("item(name TEXT, stars INTEGER) STRICT with one row 'pen', 3", () => table(pager, 'item', 'name TEXT, stars INTEGER', [['pen', 3]]));
  t.do("addColumn(pager, 'item', 'label TEXT DEFAULT 3'): 3 becomes '3'", () => P.addColumn(pager, 'item', 'label TEXT DEFAULT 3'));
  t.do("addColumn(pager, 'item', \"size INTEGER DEFAULT ' 8 '\"): ' 8 ' becomes 8", () => P.addColumn(pager, 'item', "size INTEGER DEFAULT ' 8 '"));
  t.expect('the ready SQL: SELECT * FROM item', () => query(pager, 'SELECT * FROM item'), [['pen', 3, '3', 8]]);
  t.do("note(body, n INTEGER), without STRICT, with one row 'hi', 1", () => {
    const root = tableWithText(pager, 'note', 'CREATE TABLE note(body, n INTEGER)');
    insertRow(pager, root, 1, ['hi', 1]);
  });
  t.do("addColumn(pager, 'note', \"size INTEGER DEFAULT 'big'\"): without STRICT, nothing is refused", () => P.addColumn(pager, 'note', "size INTEGER DEFAULT 'big'"));
  t.do("addColumn(pager, 'note', \"price NUMERIC DEFAULT '3.50'\")", () => P.addColumn(pager, 'note', "price NUMERIC DEFAULT '3.50'"));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'note'), "CREATE TABLE note(body, n INTEGER, size INTEGER DEFAULT 'big', price NUMERIC DEFAULT '3.50')");
  t.expect('the ready SQL: SELECT * FROM note', () => query(pager, 'SELECT * FROM note'), [['hi', 1, 'big', 3.5]]);
});

test('An empty table takes any DEFAULT, as in SQLite', (t, P) => {
  const pager = emptyFile();
  t.do('item(name TEXT) with no rows', () => table(pager, 'item', 'name TEXT'));
  t.do("addColumn(pager, 'item', \"size INTEGER DEFAULT 'big'\"): no old row will ever read it", () => P.addColumn(pager, 'item', "size INTEGER DEFAULT 'big'"));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'item'), "CREATE TABLE item(name TEXT, size INTEGER DEFAULT 'big') STRICT");
  t.expect('schema cookie', () => cookie(pager), 2);
});

test('DROP COLUMN rewrites every row without the value', (t, P) => {
  const pager = emptyFile();
  const rows: Value[][] = [];
  for (let i = 1; i <= 200; i++) rows.push([null, `name ${i}`, `city ${i % 7}`, 20 + (i % 50)]);
  let rewritten: unknown = null;
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER) with 200 rows and the index person_age', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER', rows);
    new Catalog(pager).createIndex('person_age', 'person', 'age');
  });
  t.do("dropColumn(pager, 'person', 'CITY')", () => (rewritten = P.dropColumn(pager, 'person', 'CITY')));
  t.expect('what it returns: rows rewritten', () => rewritten, 200);
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'person'), 'CREATE TABLE person(id INTEGER PRIMARY KEY, name TEXT, age INTEGER) STRICT');
  t.expect('schema cookie: two creates and one ALTER', () => cookie(pager), 3);
  t.expect('records 1, 2 and 200, as stored', () => [0, 1, 199].map(i => records(pager, 2)[i]), [[1, null, 'name 1', 21], [2, null, 'name 2', 22], [200, null, 'name 200', 20]]);
  t.expect('rows in the table', () => records(pager, 2).length, 200);
  t.expect('the ready SQL: SELECT * FROM person WHERE age = 69', () => query(pager, 'SELECT * FROM person WHERE age = 69'), [[49, 'name 49', 69], [99, 'name 99', 69], [149, 'name 149', 69], [199, 'name 199', 69]]);
});

test('DROP COLUMN takes the comma that joined the definition', (t, P) => {
  const pager = emptyFile();
  t.do("t(a TEXT, b TEXT DEFAULT 'x, y', c TEXT, d TEXT) with one row", () => {
    tableWithText(pager, 't', "CREATE TABLE t(a TEXT, b TEXT DEFAULT 'x, y', c TEXT, d TEXT) STRICT");
    insertRow(pager, 2, 1, ['1', '2', '3', '4']);
  });
  t.do("dropColumn(pager, 't', 'a'): the first column takes the comma after it", () => P.dropColumn(pager, 't', 'a'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 't'), "CREATE TABLE t(b TEXT DEFAULT 'x, y', c TEXT, d TEXT) STRICT");
  t.do("dropColumn(pager, 't', 'c'): any other takes the comma before it", () => P.dropColumn(pager, 't', 'c'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 't'), "CREATE TABLE t(b TEXT DEFAULT 'x, y', d TEXT) STRICT");
  t.do("dropColumn(pager, 't', 'd')", () => P.dropColumn(pager, 't', 'd'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 't'), "CREATE TABLE t(b TEXT DEFAULT 'x, y') STRICT");
  t.expect('the record of row 1', () => records(pager, 2), [[1, '2']]);
});

test('DROP COLUMN reads every row before it changes the first one', (t, P) => {
  const pager = emptyFile();
  let rewritten: unknown = null;
  t.do('album(name TEXT, photo TEXT) with 5 rows, each photo of 3,000 bytes: one row in each leaf', () => {
    table(pager, 'album', 'name TEXT, photo TEXT', ['ana', 'bia', 'caio', 'dora', 'eva'].map(name => [name, '*'.repeat(3000)]));
  });
  t.do("dropColumn(pager, 'album', 'photo'): now the 5 rows fit in one leaf", () => (rewritten = P.dropColumn(pager, 'album', 'photo')));
  t.expect('what it returns: rows rewritten', () => rewritten, 5);
  t.expect('the records as stored', () => records(pager, 2), [[1, 'ana'], [2, 'bia'], [3, 'caio'], [4, 'dora'], [5, 'eva']]);
});

test('DROP COLUMN leaves alone a row that ends before the column', (t, P) => {
  const pager = emptyFile();
  let rewritten: unknown = null;
  t.do("item(id INTEGER PRIMARY KEY, name TEXT) with rows 1 'pen' and 2 'cup', then the reference addColumn: 'color TEXT', 'size INTEGER'", () => {
    table(pager, 'item', 'id INTEGER PRIMARY KEY, name TEXT', [[null, 'pen'], [null, 'cup']]);
    addColumn(pager, 'item', 'color TEXT');
    addColumn(pager, 'item', 'size INTEGER');
  });
  t.do("insert row 3 [NULL, 'box', 'red', 4] with the reference insertRow", () => insertRow(pager, 2, 3, [null, 'box', 'red', 4]));
  t.do("dropColumn(pager, 'item', 'color')", () => (rewritten = P.dropColumn(pager, 'item', 'color')));
  t.expect('what it returns: rows rewritten', () => rewritten, 1);
  t.expect('the records as stored: 1 and 2 never had a color', () => records(pager, 2), [[1, null, 'pen'], [2, null, 'cup'], [3, null, 'box', 4]]);
  t.expect('the ready SQL: SELECT * FROM item', () => query(pager, 'SELECT * FROM item'), [[1, 'pen', null], [2, 'cup', null], [3, 'box', 4]]);
});

test('DROP COLUMN refuses the key, the last column and an indexed column', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, name TEXT, city TEXT) with the index person_city, solo(x TEXT), one row each, then flush()', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, name TEXT, city TEXT', [[null, 'ana', 'Natal']]);
    table(pager, 'solo', 'x TEXT', [['only']]);
    new Catalog(pager).createIndex('person_city', 'person', 'city');
    pager.flush();
  });
  t.expect("error of dropColumn(pager, 'person', 'id')", () => error(() => P.dropColumn(pager, 'person', 'id')), 'cannot drop PRIMARY KEY column: "id"');
  t.expect("error of dropColumn(pager, 'solo', 'X')", () => error(() => P.dropColumn(pager, 'solo', 'X')), 'cannot drop column "x": no other columns exist');
  t.expect("error of dropColumn(pager, 'person', 'city')", () => error(() => P.dropColumn(pager, 'person', 'city')), 'error in index person_city after drop column: no such column: city');
  t.expect("error of dropColumn(pager, 'person', 'age')", () => error(() => P.dropColumn(pager, 'person', 'age')), 'no such column: age');
  t.expect('schema cookie, unchanged', () => cookie(pager), 3);
  t.expect('pages waiting for the flush: none', () => dirtyPages(pager), []);
  t.do('only_key(id INTEGER PRIMARY KEY), then flush()', () => {
    table(pager, 'only_key', 'id INTEGER PRIMARY KEY');
    pager.flush();
  });
  t.expect("error of dropColumn(pager, 'only_key', 'id'): the key is checked first", () => error(() => P.dropColumn(pager, 'only_key', 'id')), 'cannot drop PRIMARY KEY column: "id"');
});

test('A comma inside the parentheses of a type does not end the definition', (t, P) => {
  const pager = emptyFile();
  t.do("book(id INTEGER PRIMARY KEY, price DECIMAL(10, 2), title TEXT) with one row", () => {
    tableWithText(pager, 'book', 'CREATE TABLE book(id INTEGER PRIMARY KEY, price DECIMAL(10, 2), title TEXT)');
    insertRow(pager, 2, 1, [null, 9.5, 'sql']);
  });
  t.do("addColumn(pager, 'book', 'tax DECIMAL(4, 1) DEFAULT 0')", () => P.addColumn(pager, 'book', 'tax DECIMAL(4, 1) DEFAULT 0'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'book'), 'CREATE TABLE book(id INTEGER PRIMARY KEY, price DECIMAL(10, 2), title TEXT, tax DECIMAL(4, 1) DEFAULT 0)');
  t.do("dropColumn(pager, 'book', 'price')", () => P.dropColumn(pager, 'book', 'price'));
  t.expect('the CREATE TABLE', () => sqlOf(pager, 'book'), 'CREATE TABLE book(id INTEGER PRIMARY KEY, title TEXT, tax DECIMAL(4, 1) DEFAULT 0)');
  t.expect('the record of row 1', () => records(pager, 2), [[1, null, 'sql']]);
});

test('An index that spells the column in another case still counts', (t, P) => {
  const pager = emptyFile();
  t.do('person(id INTEGER PRIMARY KEY, city TEXT) and the index CREATE INDEX person_city ON PERSON(CITY), as SQLite keeps it', () => {
    table(pager, 'person', 'id INTEGER PRIMARY KEY, city TEXT', [[null, 'Natal']]);
    const root = pager.allocate();
    root.init(PageKind.INDEX_LEAF);
    pager.markDirty(root);
    indexInsert(pager, root.number, ['Natal', 1]);
    insertRow(pager, 1, 2, ['index', 'person_city', 'person', root.number, 'CREATE INDEX person_city ON PERSON(CITY)']);
  });
  t.expect("error of dropColumn(pager, 'person', 'city')", () => error(() => P.dropColumn(pager, 'person', 'city')), 'error in index person_city after drop column: no such column: city');
  t.do("renameColumn(pager, 'person', 'city', 'town')", () => P.renameColumn(pager, 'person', 'city', 'town'));
  t.expect('the CREATE INDEX of person_city', () => sqlOf(pager, 'person_city'), 'CREATE INDEX person_city ON PERSON(town)');
});

test('An index of another table on a column of the same name stays out of it', (t, P) => {
  const pager = emptyFile();
  t.do('person(name TEXT, nickname TEXT, kind TEXT) and pet(name TEXT, kind TEXT), with the indexes person_nickname, pet_name, pet_kind and person_name', () => {
    table(pager, 'person', 'name TEXT, nickname TEXT, kind TEXT', [['ana', 'aninha', 'a']]);
    table(pager, 'pet', 'name TEXT, kind TEXT', [['rex', 'dog']]);
    const catalog = new Catalog(pager);
    catalog.createIndex('person_nickname', 'person', 'nickname');
    catalog.createIndex('pet_name', 'pet', 'name');
    catalog.createIndex('pet_kind', 'pet', 'kind');
    catalog.createIndex('person_name', 'person', 'name');
  });
  t.do("renameColumn(pager, 'person', 'name', 'full_name')", () => P.renameColumn(pager, 'person', 'name', 'full_name'));
  t.expect('the CREATE INDEX of person_name', () => sqlOf(pager, 'person_name'), 'CREATE INDEX person_name ON person(full_name)');
  t.expect('the CREATE INDEX of pet_name, untouched', () => sqlOf(pager, 'pet_name'), 'CREATE INDEX pet_name ON pet(name)');
  t.expect("dropColumn(pager, 'person', 'kind'): rows rewritten", () => P.dropColumn(pager, 'person', 'kind'), 1);
});

test('RENAME TO finds the ON of an index in any case', (t, P) => {
  const pager = emptyFile();
  t.do('person(name TEXT) and the index CREATE INDEX person_name on person(name), as SQLite would keep it', () => {
    table(pager, 'person', 'name TEXT', [['ana']]);
    const root = pager.allocate();
    root.init(PageKind.INDEX_LEAF);
    pager.markDirty(root);
    indexInsert(pager, root.number, ['ana', 1]);
    insertRow(pager, 1, 2, ['index', 'person_name', 'person', root.number, 'CREATE INDEX person_name on person(name)']);
  });
  t.do("renameTable(pager, 'person', 'client')", () => P.renameTable(pager, 'person', 'client'));
  t.expect('the CREATE INDEX of person_name', () => sqlOf(pager, 'person_name'), 'CREATE INDEX person_name on "client"(name)');
});
