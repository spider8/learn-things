// Catalog tests. The pager, the cursors and insertRow are the reference ones; the rows of
// sqlite_schema are read straight from page 1, never through the piece being tested.

// A file with nothing in it but page 1.
function emptyFile(P: TestPieces): Pager {
  return new P.Pager(new Disk(), 64);
}

// The columns of a CREATE TABLE, as the parser gives them: 'id INTEGER PRIMARY KEY, name TEXT'.
function columns(text: string): Column[] {
  const statement = parse(`CREATE TABLE x (${text})`);
  return statement.kind === 'create-table' ? statement.columns : [];
}

// Every row of sqlite_schema, read from page 1 with the reference cursor: [rowid, type, name, tbl_name, rootpage, sql].
function schemaRows(pager: Pager): Value[][] {
  const out: Value[][] = [];
  const cursor = new Cursor(pager, 1);
  for (let ok = cursor.first(); ok; ok = cursor.next()) out.push([cursor.rowid(), ...cursor.record()]);
  return out;
}

// The schema cookie: bytes 40 to 43 of the file header.
function cookie(pager: Pager): number {
  return getU32(pager.page(1).data, Header.SCHEMA_COOKIE);
}

// Every key of an index, in order, read with the reference cursor.
function indexKeys(pager: Pager, root: number): Value[][] {
  const out: Value[][] = [];
  const cursor = new IndexCursor(pager, root);
  for (let ok = cursor.first(); ok && out.length < 1000; ok = cursor.next()) out.push(cursor.key());
  return out;
}

// The message of the error an action throws, or null when it throws nothing.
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

test('A new file has no tables and no indexes', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.expect('catalog.tables()', () => catalog.tables(), []);
  t.expect('catalog.indexes()', () => catalog.indexes(), []);
  t.expect('schema cookie', () => cookie(pager), 0);
  t.do("catalog.createTable('t', [id INTEGER PRIMARY KEY], true)", () => { catalog.createTable('t', columns('id INTEGER PRIMARY KEY'), true); });
  t.expect('how many tables now', () => catalog.tables().length, 1);
});

test('createTable writes one row to sqlite_schema', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  let made: TableInfo | null = null;
  t.do("catalog.createTable('person', [id INTEGER PRIMARY KEY, name TEXT, height REAL], true)", () => {
    made = catalog.createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT, height REAL'), true);
  });
  t.expect('the table it returns', () => made, { name: 'person', root: 2, columns: columns('id INTEGER PRIMARY KEY, name TEXT, height REAL'), strict: true });
  t.expect('the rows of sqlite_schema, read from page 1', () => schemaRows(pager), [
    [1, 'table', 'person', 'person', 2, 'CREATE TABLE person(id INTEGER PRIMARY KEY, name TEXT, height REAL) STRICT'],
  ]);
  t.expect('kind of page 2, the new root', () => kindOf(pager, 2), PageKind.TABLE_LEAF);
  t.expect('cells in page 2', () => pager.page(2).cellCount, 0);
});

test('Without STRICT, the types stay as they were declared', (t, P) => {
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
  t.expect('the table it returns', () => made, { name: 'book', root: 2, columns: columns(declared), strict: false });
  // A column with no type is only its name: no space after it.
  t.expect('the sql of each row of sqlite_schema', () => schemaRows(pager).map(r => r[5]), [
    'CREATE TABLE book(id INTEGER PRIMARY KEY, title VARCHAR(80), price DECIMAL(10, 2), extra)',
    'CREATE TABLE tag(id INTEGER PRIMARY KEY, label ANY, data BLOB) STRICT',
  ]);
  t.expect('catalog.tables()', () => catalog.tables(), [
    { name: 'book', root: 2, columns: columns(declared), strict: false },
    { name: 'tag', root: 3, columns: columns('id INTEGER PRIMARY KEY, label ANY, data BLOB'), strict: true },
  ]);
});

test('Each table and index raises the schema cookie by one', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('a', [x INTEGER], true)", () => catalog.createTable('a', columns('x INTEGER'), true));
  t.expect('schema cookie', () => cookie(pager), 1);
  t.do("catalog.createTable('b', [y TEXT], true)", () => catalog.createTable('b', columns('y TEXT'), true));
  t.expect('schema cookie', () => cookie(pager), 2);
  t.do("catalog.createIndex('a_x', 'a', 'x')", () => catalog.createIndex('a_x', 'a', 'x'));
  t.expect('schema cookie', () => cookie(pager), 3);
  t.expect('page 1 is dirty, waiting for the flush', () => pager.isDirty(1), true);
});

test('New rows go after the last one, each on a new root', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("create tables a, b and c", () => {
    for (const name of ['a', 'b', 'c']) catalog.createTable(name, columns('v TEXT'), true);
  });
  t.expect('rowid, name and root of each row', () => schemaRows(pager).map(r => [r[0], r[2], r[4]]), [[1, 'a', 2], [2, 'b', 3], [3, 'c', 4]]);
  t.expect('pages in the file', () => pager.pageCount, 4);
});

test('A dropped table leaves its rowid behind', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do('create tables a and b, then take the row of a out of sqlite_schema, as DROP TABLE does', () => {
    catalog.createTable('a', columns('v TEXT'), true);
    catalog.createTable('b', columns('v TEXT'), true);
    deleteRow(pager, 1, 1);
    putU32(pager.page(1).data, Header.SCHEMA_COOKIE, 7);
  });
  t.expect('rowids in sqlite_schema', () => schemaRows(pager).map(r => r[0]), [2]);
  t.do("catalog.createTable('c', [v TEXT], true)", () => { catalog.createTable('c', columns('v TEXT'), true); });
  t.expect('rowid and name of each row', () => schemaRows(pager).map(r => [r[0], r[2]]), [[2, 'b'], [3, 'c']]);
  t.expect('schema cookie, which was 7', () => cookie(pager), 8);
});

test('Page 1 is dirty even when the new row goes to another page', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do('the reference creates 60 tables: sqlite_schema no longer fits in page 1', () => {
    const reference = new Catalog(pager);
    for (let i = 1; i <= 60; i++) reference.createTable(`table_${i}`, columns('a INTEGER, b TEXT, c REAL'), true);
    pager.flush();
  });
  t.expect('kind of page 1: interior', () => kindOf(pager, 1), 5);
  t.expect('isDirty(1)', () => pager.isDirty(1), false);
  t.do("catalog.createTable('last', [v TEXT], true)", () => { catalog.createTable('last', columns('v TEXT'), true); });
  t.expect('schema cookie', () => cookie(pager), 61);
  t.expect('isDirty(1)', () => pager.isDirty(1), true);
});

test('tables() reads the columns back from the stored SQL', (t, P) => {
  const pager = emptyFile(P);
  t.do('two tables created by the reference catalog', () => {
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

test('Rows written by SQLite: other spellings, and a row with no SQL', (t, P) => {
  const pager = emptyFile(P);
  t.do('page 1 with the rows SQLite writes for a table with a UNIQUE column and an index', () => {
    insertRow(pager, 1, 1, ['table', 'Person', 'Person', 2, 'CREATE TABLE "Person" (\n  id INTEGER PRIMARY KEY,\n  name TEXT\n) STRICT']);
    // An automatic index has no SQL: SQLite makes it from the UNIQUE.
    insertRow(pager, 1, 2, ['index', 'sqlite_autoindex_Person_1', 'Person', 3, null]);
    insertRow(pager, 1, 3, ['index', 'person_name', 'Person', 4, 'CREATE INDEX person_name ON Person (name)']);
    // Without STRICT, SQLite takes any type name, and a column with none.
    insertRow(pager, 1, 4, ['table', 'note', 'note', 5, 'CREATE TABLE note (body varchar(200), stars)']);
  });
  const catalog = new P.Catalog(pager);
  t.expect('catalog.tables()', () => catalog.tables(), [
    { name: 'Person', root: 2, columns: columns('id INTEGER PRIMARY KEY, name TEXT'), strict: true },
    { name: 'note', root: 5, columns: columns('body varchar(200), stars'), strict: false },
  ]);
  t.expect('catalog.indexes()', () => catalog.indexes(), [{ name: 'person_name', table: 'Person', column: 'name', root: 4 }]);
});

test('table(name) ignores case and refuses names it does not know', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('Person', [id INTEGER PRIMARY KEY], true)", () => catalog.createTable('Person', columns('id INTEGER PRIMARY KEY'), true));
  t.expect("catalog.table('PERSON').name", () => catalog.table('PERSON').name, 'Person');
  t.expect("catalog.table('person').root", () => catalog.table('person').root, 2);
  t.expect("error of catalog.table('nobody')", () => error(() => catalog.table('nobody')), 'no such table: nobody');
  t.expect("error of catalog.table('person_x')", () => error(() => catalog.table('person_x')), 'no such table: person_x');
  t.expect("error of catalog.table('Nobody'), with the name as it was asked for", () => error(() => catalog.table('Nobody')), 'no such table: Nobody');
  t.expect('the error is an SQLError', () => {
    try {
      return catalog.table('nobody').name;
    } catch (e) {
      return e instanceof SQLError;
    }
  }, true);
});

test('Tables and indexes share their names', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('t', [a TEXT], true), createIndex('t_a', 't', 'a')", () => {
    catalog.createTable('t', columns('a TEXT'), true);
    catalog.createIndex('t_a', 't', 'a');
  });
  t.expect("error of createTable('T', …)", () => error(() => catalog.createTable('T', columns('b TEXT'), true)), 'table T already exists');
  t.expect("error of createTable('T_A', …)", () => error(() => catalog.createTable('T_A', columns('b TEXT'), true)), 'table T_A already exists');
  t.expect("error of createIndex('t', 't', 'a')", () => error(() => catalog.createIndex('t', 't', 'a')), 'index t already exists');
  t.expect('rows in sqlite_schema, unchanged', () => schemaRows(pager).length, 2);
  t.expect('schema cookie, unchanged', () => cookie(pager), 2);
  t.expect('pages in the file: nothing was allocated', () => pager.pageCount, 3);
  t.do("catalog.createTable('Person', [City TEXT], true)", () => { catalog.createTable('Person', columns('City TEXT'), true); });
  t.expect("error of createTable('person', …)", () => error(() => catalog.createTable('person', columns('b TEXT'), true)), 'table person already exists');
  t.expect("createIndex('person_city', 'person', 'city'), with the names as declared", () => {
    const made = catalog.createIndex('person_city', 'person', 'city');
    return [made.table, made.column];
  }, ['Person', 'City']);
});

test('createIndex puts in every row the table already has', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  let made: IndexInfo | null = null;
  t.do("the table person(id INTEGER PRIMARY KEY, name TEXT), created by the reference catalog", () => {
    new Catalog(pager).createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT'), true);
  });
  t.do("insert rows 1 'bia', 2 'caio', 3 'ana', 4 NULL and 5 'ana' with the reference insertRow", () => {
    // The INTEGER PRIMARY KEY column is the rowid, stored as NULL in the record.
    const names: Value[] = ['bia', 'caio', 'ana', null, 'ana'];
    names.forEach((name, i) => insertRow(pager, 2, i + 1, [null, name]));
  });
  t.do("catalog.createIndex('person_name', 'PERSON', 'NAME')", () => {
    made = catalog.createIndex('person_name', 'PERSON', 'NAME');
  });
  t.expect('the index it returns', () => made, { name: 'person_name', table: 'person', column: 'name', root: 3 });
  t.expect('kind of page 3, the root of the index', () => kindOf(pager, 3), PageKind.INDEX_LEAF);
  t.expect('keys of the index, in order', () => indexKeys(pager, 3), [[null, 4], ['ana', 3], ['ana', 5], ['bia', 1], ['caio', 2]]);
  t.expect('the row of the index in sqlite_schema', () => schemaRows(pager)[1], [2, 'index', 'person_name', 'person', 3, 'CREATE INDEX person_name ON person(name)']);
  t.expect('catalog.indexes()', () => catalog.indexes(), [{ name: 'person_name', table: 'person', column: 'name', root: 3 }]);
});

test('createIndex reads old rows through tableRow', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("person(id INTEGER PRIMARY KEY, name TEXT) with rows 1 'bia' and 2 'caio', by the reference", () => {
    new Catalog(pager).createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT'), true);
    insertRow(pager, 2, 1, [null, 'bia']);
    insertRow(pager, 2, 2, [null, 'caio']);
  });
  t.do("the reference addColumn adds 'age INTEGER DEFAULT 30': rows 1 and 2 keep two values", () => addColumn(pager, 'person', 'age INTEGER DEFAULT 30'));
  t.do("insert row 3 [NULL, 'ana', 41] with the reference insertRow", () => insertRow(pager, 2, 3, [null, 'ana', 41]));
  t.do("catalog.createIndex('person_age', 'person', 'age')", () => catalog.createIndex('person_age', 'person', 'age'));
  t.expect('pages in the file: the index root is page 3', () => pager.pageCount, 3);
  t.expect('keys of the index: the old rows read the default, 30', () => indexKeys(pager, 3), [[30, 1], [30, 2], [41, 3]]);
});

test('createIndex refuses what it cannot index', (t, P) => {
  const pager = emptyFile(P);
  const catalog = new P.Catalog(pager);
  t.do("catalog.createTable('person', [id INTEGER PRIMARY KEY, name TEXT], true)", () => catalog.createTable('person', columns('id INTEGER PRIMARY KEY, name TEXT'), true));
  t.expect("error of createIndex('i', 'nobody', 'name')", () => error(() => catalog.createIndex('i', 'nobody', 'name')), 'no such table: nobody');
  t.expect("error of createIndex('i', 'person', 'age')", () => error(() => catalog.createIndex('i', 'person', 'age')), 'no such column: age');
  t.expect("error of createIndex('i', 'person', 'id')", () => error(() => catalog.createIndex('i', 'person', 'id')), 'id is the rowid: the table is already ordered by it');
  t.expect('pages in the file: nothing was allocated', () => pager.pageCount, 2);
  t.expect('catalog.indexes()', () => catalog.indexes(), []);
});

test('What createTable writes, a new catalog reads', (t, P) => {
  const pager = emptyFile(P);
  t.do("createTable('event', …) and createIndex('event_kind', …), then flush()", () => {
    const catalog = new P.Catalog(pager);
    catalog.createTable('event', columns('id INTEGER PRIMARY KEY, kind TEXT, value REAL'), true);
    catalog.createIndex('event_kind', 'event', 'kind');
    pager.flush();
  });
  // A new pager on the same disk: only what reached the file counts.
  const reopened = new P.Pager(pager.disk, 64);
  const catalog = new P.Catalog(reopened);
  t.expect("catalog.table('event')", () => catalog.table('event'), { name: 'event', root: 2, columns: columns('id INTEGER PRIMARY KEY, kind TEXT, value REAL'), strict: true });
  t.expect('catalog.indexes()', () => catalog.indexes(), [{ name: 'event_kind', table: 'event', column: 'kind', root: 3 }]);
  t.expect('schema cookie in the file', () => cookie(reopened), 2);
});
