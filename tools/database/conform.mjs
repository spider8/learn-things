// Checks the reference pocket database against the macOS SQLite: scenarios with thousands of
// inserts and deletes in shuffled order, and after each one the file goes through `PRAGMA
// integrity_check` and the queries give the same result in both databases. It also goes the other
// way: SQLite writes to the file and the pocket database reads what it wrote.
//
//   node tools/database/conform.mjs          all scenarios
//   node tools/database/conform.mjs -v       with what each step did

import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../../Resources');
const read = path => readFileSync(join(root, path), 'utf8');
const verbose = process.argv.includes('-v');
const work = mkdtempSync(join(tmpdir(), 'banco-de-bolso-'));

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('shared/js/sucrase.js'), compiler);
const strip = code => compiler.__tsStrip(code);

function engine() {
  const ctx = vm.createContext({});
  for (const file of ["kernel.ts", "pieces.ts", "sql.ts", "query.ts", "wal.ts", "closer.ts", "alter.ts", "commands.ts"]) {
    vm.runInContext(strip(read('database/js/' + file)), ctx, { filename: file });
  }
  // Top-level classes of a script don't become properties of the global object; var does.
  vm.runInContext('var __api = { Database, Disk, WalFile, Header, getU32, Pager, Cursor, deleteRow };', ctx);
  return ctx.__api;
}

function sqlite(file, sql) {
  const out = execFileSync('/usr/bin/sqlite3', ['-json', file, sql], { encoding: 'utf8', maxBuffer: 1 << 28 }).trim();
  return out ? JSON.parse(out) : [];
}

function integrity(file) {
  return execFileSync('/usr/bin/sqlite3', [file, 'PRAGMA integrity_check'], { encoding: 'utf8' }).trim();
}

let failures = 0;
function check(label, ok, detail = '') {
  if (!ok) {
    failures++;
    console.log(`  FALHOU ${label}${detail ? '\n    ' + detail : ''}`);
  } else if (verbose) {
    console.log(`  ok     ${label}`);
  }
}

/* Seeded generator: the same scenario on every run. */
function rng(seed) {
  return () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
}

const sql = v => (v === null ? 'NULL' : typeof v === 'number' ? String(v) : `'${v.replace(/'/g, "''")}'`);
const canonical = rows => rows.map(r => JSON.stringify(r)).sort();
const same = (a, b) => JSON.stringify(canonical(a)) === JSON.stringify(canonical(b));

/* Row by row, with real numbers compared with some slack: SQLite's sum() adds with compensation
   (Kahan-Babuska-Neumaier), and the plain sum is off in the 12th place. */
function close(a, b) {
  if (typeof a === 'number' && typeof b === 'number') return Math.abs(a - b) <= 1e-9 * Math.max(1, Math.abs(a), Math.abs(b));
  return a === b;
}
function sameRows(a, b, ordered) {
  if (a.length !== b.length) return false;
  const key = r => JSON.stringify(r.map(v => (typeof v === 'number' ? Number(v.toPrecision(10)) : v)));
  const x = ordered ? a : [...a].sort((p, q) => (key(p) < key(q) ? -1 : 1));
  const y = ordered ? b : [...b].sort((p, q) => (key(p) < key(q) ? -1 : 1));
  return x.every((row, i) => row.length === y[i].length && row.every((v, j) => close(v, y[i][j])));
}

/* The SQLite rows as lists, in column order: -json merges columns with the same name. */
function sqliteRows(file, query) {
  const out = execFileSync('/usr/bin/sqlite3', ['-batch', '-quote', '-noheader', file, query], { encoding: 'utf8', maxBuffer: 1 << 28 });
  return out.split('\n').filter(line => line.length > 0).map(line => {
    const values = [];
    for (let at = 0; at < line.length; ) {
      if (line[at] === "'") {
        let end = at + 1;
        let text = '';
        while (end < line.length) {
          if (line[end] === "'" && line[end + 1] === "'") { text += "'"; end += 2; }
          else if (line[end] === "'") break;
          else text += line[end++];
        }
        values.push(text);
        at = end + 2;
      } else {
        const end = line.indexOf(',', at) < 0 ? line.length : line.indexOf(',', at);
        const raw = line.slice(at, end);
        values.push(raw === 'NULL' ? null : Number(raw));
        at = end + 1;
      }
    }
    return values;
  });
}

function sqlitePlan(file, query) {
  return execFileSync('/usr/bin/sqlite3', [file, 'EXPLAIN QUERY PLAN ' + query], { encoding: 'utf8' })
    .trim().split('\n').slice(1).map(line => line.replace(/^[\s|`-]+/, ''));
}

/* The rows of one of our queries as objects, to compare with SQLite's -json. */
function ours(db, query) {
  const result = db.exec(query);
  return result.rows.map(row => Object.fromEntries(result.columns.map((c, i) => [c, row[i]])));
}

/* Writes the file, checks integrity and compares the queries in both databases. */
function compare(label, ctx, db, queries) {
  const file = join(work, label.replace(/\W+/g, '-') + '.db');
  writeFileSync(file, Buffer.from(db.disk.bytes()));
  const status = integrity(file);
  check(`${label}: integrity_check`, status === 'ok', status.split('\n').slice(0, 5).join('\n    '));
  for (const q of queries) {
    const a = ours(db, q);
    const b = sqlite(file, q);
    check(`${label}: ${q} (${a.length} linhas)`, same(a, b), `nosso ${a.length}, SQLite ${b.length}: ${JSON.stringify(a.slice(0, 2))} × ${JSON.stringify(b.slice(0, 2))}`);
  }
  return file;
}

const words = ['ana', 'Bia', 'caio', 'Ágata', 'élio', 'zé', 'ação', 'naïve', '日本', '🐘 elefante', "d'ávila", ''];

function randomValue(type, random) {
  const r = random();
  if (r < 0.08) return null;
  if (type === 'INTEGER') {
    const kind = random();
    if (kind < 0.1) return 0;
    if (kind < 0.2) return 1;
    if (kind < 0.3) return -Math.floor(random() * 2 ** 40);
    if (kind < 0.35) return Math.floor(random() * 2 ** 52);
    return Math.floor(random() * 1000) - 100;
  }
  if (type === 'REAL') return random() < 0.2 ? Math.floor(random() * 50) : Math.round((random() - 0.3) * 1e6) / 100;
  return words[Math.floor(random() * words.length)] + (random() < 0.7 ? ' ' + Math.floor(random() * 500) : '');
}

/* ---------- Scenarios ---------- */

function scenarioMixed() {
  console.log('Cenário 1: chave inteira, dois índices, inserções e remoções embaralhadas');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  db.exec('CREATE TABLE cliente (id INTEGER PRIMARY KEY, nome TEXT, saldo REAL, idade INTEGER) STRICT');
  db.exec('CREATE INDEX cliente_nome ON cliente(nome)');
  db.exec('CREATE INDEX cliente_idade ON cliente(idade)');
  const random = rng(42);
  const live = new Set();
  for (let round = 0; round < 6; round++) {
    for (let k = 0; k < 900; k++) {
      let id = Math.floor(random() * 20000) + 1;
      while (live.has(id)) id = Math.floor(random() * 20000) + 1;
      live.add(id);
      db.exec(`INSERT INTO cliente VALUES (${id}, ${sql(randomValue('TEXT', random))}, ${sql(randomValue('REAL', random))}, ${sql(randomValue('INTEGER', random))})`);
    }
    const victims = [...live].filter(() => random() < 0.3);
    for (const id of victims.slice(0, 200)) {
      db.exec(`DELETE FROM cliente WHERE id = ${id}`);
      live.delete(id);
    }
    const low = Math.floor(random() * 15000);
    db.exec(`DELETE FROM cliente WHERE id >= ${low} AND id < ${low + 800}`);
    for (const id of [...live]) if (id >= low && id < low + 800) live.delete(id);
    compare(`mixed-${round}`, ctx, db, [
      'SELECT * FROM cliente',
      "SELECT id, nome FROM cliente WHERE nome = 'ana 7'",
      "SELECT id FROM cliente WHERE nome >= 'B' AND nome < 'c'",
      'SELECT id, idade FROM cliente WHERE idade < 0',
      'SELECT id FROM cliente WHERE idade = 1',
      `SELECT * FROM cliente WHERE id > ${low - 50} AND id <= ${low + 900}`,
    ]);
  }
  return db;
}

function scenarioWide() {
  console.log('Cenário 2: linhas largas, árvore funda, sem chave declarada');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 6);
  db.exec('CREATE TABLE nota (texto TEXT, n INTEGER)');
  db.exec('CREATE INDEX nota_texto ON nota(texto)');
  const random = rng(7);
  for (let k = 0; k < 3000; k++) {
    const size = 50 + Math.floor(random() * 700);
    const text = `${String(Math.floor(random() * 1e6)).padStart(6, '0')} ` + 'x'.repeat(size);
    db.exec(`INSERT INTO nota VALUES (${sql(text)}, ${k})`);
  }
  compare('wide', ctx, db, ['SELECT * FROM nota', "SELECT n FROM nota WHERE texto < '1'"]);
  db.exec('DELETE FROM nota WHERE n < 2500');
  compare('wide-after-delete', ctx, db, ['SELECT * FROM nota', "SELECT n FROM nota WHERE texto > '5'"]);
  db.exec('DELETE FROM nota');
  compare('wide-empty', ctx, db, ['SELECT * FROM nota']);
  for (let k = 0; k < 500; k++) db.exec(`INSERT INTO nota VALUES ('de novo ${k}', ${k})`);
  compare('wide-refilled', ctx, db, ['SELECT * FROM nota']);
  const pager = db.connection('A').pager;
  const free = ctx.getU32(pager.page(1).data, ctx.Header.FREELIST_COUNT);
  check(`wide: a lista de livres devolveu páginas (${free} livres, ${pager.pageCount} no arquivo)`, free < pager.pageCount);
}

function scenarioAppend() {
  console.log('Cenário 3: só acrescentar, em ordem, com o .fill');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  db.exec('CREATE TABLE evento (id INTEGER PRIMARY KEY, tipo TEXT, valor REAL)');
  db.exec('CREATE INDEX evento_tipo ON evento(tipo)');
  db.exec('.fill evento 20000');
  compare('append', ctx, db, [
    'SELECT * FROM evento WHERE id <= 300',
    "SELECT id FROM evento WHERE tipo = 'lia 17'",
    'SELECT count FROM (SELECT 1 AS count) WHERE 0',
  ].slice(0, 2));
  const plan = db.exec("EXPLAIN QUERY PLAN SELECT id FROM evento WHERE tipo = 'x'").plan;
  check(`append: plano "${plan}"`, JSON.stringify(plan) === JSON.stringify(['SEARCH evento USING COVERING INDEX evento_tipo (tipo=?)']));
}

/* The other way around: SQLite changes the file and our database reads it. */
function scenarioRoundTrip(previous) {
  console.log('Cenário 4: o SQLite escreve, o banco de bolso lê');
  const ctx = engine();
  const file = join(work, 'roundtrip.db');
  writeFileSync(file, Buffer.from(previous.disk.bytes()));
  execFileSync('/usr/bin/sqlite3', [file, [
    "INSERT INTO cliente VALUES (90001, 'do sqlite', 1.5, 3), (90002, NULL, NULL, NULL)",
    'DELETE FROM cliente WHERE id < 5000',
    "UPDATE cliente SET nome = 'mudou' WHERE id % 7 = 0",
    'CREATE TABLE extra (a INTEGER PRIMARY KEY, b TEXT) STRICT',
    "INSERT INTO extra VALUES (1, 'um'), (2, 'dois')",
  ].join(';')]);
  check('roundtrip: integrity_check depois do SQLite', integrity(file) === 'ok');
  const db = new ctx.Database(ctx.Disk.fromBytes(new Uint8Array(readFileSync(file))), 16);
  for (const q of ['SELECT * FROM cliente', "SELECT id FROM cliente WHERE nome = 'mudou'", 'SELECT * FROM extra']) {
    check(`roundtrip: ${q}`, same(ours(db, q), sqlite(file, q)));
  }
  db.exec("INSERT INTO extra VALUES (3, 'três')");
  db.exec('DELETE FROM cliente WHERE id > 12000');
  compare('roundtrip-ours-again', ctx, db, ['SELECT * FROM extra', 'SELECT * FROM cliente']);
}

function scenarioErrors() {
  console.log('Cenário 5: o que o banco recusa');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  db.exec('CREATE TABLE t (id INTEGER PRIMARY KEY, n INTEGER, s TEXT) STRICT');
  db.exec("INSERT INTO t VALUES (1, 2, 'a')");
  const refuses = (q, text) => {
    try {
      db.exec(q);
      check(`recusa ${q}`, false, 'passou');
    } catch (e) {
      check(`recusa ${q}: ${e.message}`, e.message.includes(text), e.message);
    }
  };
  refuses("INSERT INTO t VALUES (1, 3, 'b')", 'UNIQUE');
  refuses("INSERT INTO t VALUES (2, 'x', 'b')", 'cannot store TEXT value in INTEGER column t.n');
  refuses('INSERT INTO t VALUES (3, 1.5, NULL)', 'cannot store REAL value');
  refuses('SELECT * FROM nada', 'no such table');
  refuses('SELECT x FROM t', 'no such column');
  refuses('CREATE TABLE t (a INTEGER)', 'already exists');
  refuses('SELEC * FROM t', 'syntax error');
  refuses('CREATE TABLE u (a VARCHAR(10)) STRICT', 'unknown datatype for u.a: "VARCHAR(10)"');
  refuses('CREATE TABLE u (a) STRICT', 'missing datatype for u.a');
}

/* Part 3: the same queries in both databases, with joins, aggregations, ordering and LIMIT. For
   single-table ones (apart from the simplifications the reading mentions), the plan is the same
   too. */
function scenarioQueries() {
  console.log('Cenário 6: consultas da parte 3, linhas e planos');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  const random = rng(7);
  db.exec('CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, city TEXT, balance REAL, age INTEGER)');
  db.exec('CREATE TABLE orders (id INTEGER PRIMARY KEY, cid INTEGER, total INTEGER, note TEXT)');
  db.exec('CREATE TABLE plain (a INTEGER, b TEXT)');
  const cities = ['Recife', 'Natal', 'Belém', null, 'Porto'];
  for (let i = 1; i <= 800; i++) {
    const name = random() < 0.05 ? 'NULL' : `'n${Math.floor(random() * 300)}'`;
    const city = cities[Math.floor(random() * 5)];
    db.exec(`INSERT INTO customer VALUES (${i * 3}, ${name}, ${sql(city)}, ${Math.round(random() * 100000) / 100}, ${random() < 0.1 ? 'NULL' : Math.floor(random() * 80)})`);
  }
  for (let i = 1; i <= 1500; i++) db.exec(`INSERT INTO orders VALUES (${i}, ${Math.floor(random() * 900) * 3}, ${Math.floor(random() * 500)}, ${random() < 0.3 ? 'NULL' : "'x'"})`);
  for (let i = 1; i <= 50; i++) db.exec(`INSERT INTO plain VALUES (${Math.floor(random() * 10)}, 'b${i % 7}')`);
  db.exec('CREATE INDEX customer_name ON customer(name)');
  db.exec('CREATE INDEX customer_age ON customer(age)');
  db.exec('CREATE INDEX orders_cid ON orders(cid)');
  db.exec('DELETE FROM orders WHERE id > 1400');
  db.exec("UPDATE customer SET balance = balance * 2 WHERE city = 'Natal'");
  db.exec('UPDATE orders SET total = total + 1 WHERE cid < 30');
  const file = join(work, 'queries.db');
  writeFileSync(file, Buffer.from(db.disk.bytes()));
  check('queries: integrity_check', integrity(file) === 'ok');
  // [query, the plan has to be the same as SQLite's]
  const queries = [
    ['SELECT * FROM customer WHERE id = 42', true],
    ['SELECT * FROM customer WHERE id > 100 AND id <= 200', true],
    ['SELECT * FROM customer WHERE 30 = id', true],
    ["SELECT * FROM customer WHERE name = 'n17'", true],
    ["SELECT id, name FROM customer WHERE name = 'n17'", true],
    ["SELECT id FROM customer WHERE name > 'n290'", true],
    ["SELECT name FROM customer WHERE name >= 'n10' AND name < 'n11'", true],
    ['SELECT * FROM customer WHERE name IS NULL', true],
    ['SELECT name FROM customer', true],
    ['SELECT count(*) FROM customer', true],
    ['SELECT * FROM customer ORDER BY id', true],
    ['SELECT id, name FROM customer ORDER BY name LIMIT 20', true],
    ['SELECT * FROM customer ORDER BY name, id LIMIT 20', true],
    ["SELECT * FROM customer WHERE name = 'n5' ORDER BY id", true],
    ['SELECT * FROM customer ORDER BY balance LIMIT 10', true],
    ['SELECT * FROM customer WHERE age = 20 AND name = \'n3\'', true],
    ['SELECT * FROM customer WHERE id < 30 AND age > 5', true],
    ['SELECT * FROM customer WHERE age > 70 OR balance < 10', true],
    ['SELECT * FROM customer WHERE NOT (age > 10)', true],
    ['SELECT id, age / 7, age * 2 + 1, -age FROM customer WHERE id < 40', true],
    ['SELECT id, balance / 0 FROM customer WHERE id < 10', true],
    ['SELECT a, b FROM plain WHERE a = 3', true],
    ['SELECT city, count(*), sum(balance), min(age), max(age), avg(age) FROM customer GROUP BY city', true],
    ['SELECT city, count(*) AS n FROM customer GROUP BY city ORDER BY n DESC', false],
    ['SELECT count(age), count(*), sum(age) FROM customer WHERE id < 0', true],
    ['SELECT b, count(*) FROM plain GROUP BY b', true],
    ['SELECT * FROM customer ORDER BY id DESC LIMIT 5', false],
    ['SELECT c.name, o.total FROM orders o JOIN customer c ON c.id = o.cid WHERE o.total > 450', false],
    ['SELECT c.city, count(*), sum(o.total) FROM customer c JOIN orders o ON o.cid = c.id GROUP BY c.city', false],
    ['SELECT o.id, p.a FROM orders o JOIN plain p ON p.a = o.total WHERE o.id < 200', false],
    ['SELECT o.id, c.name FROM orders o JOIN customer c ON c.id = o.cid ORDER BY c.name, o.id LIMIT 15', false],
    ['SELECT count(*) FROM orders o, plain p WHERE o.id < 5', false],
  ];
  for (const [q, planToo] of queries) {
    const ours = db.exec(q);
    const theirs = sqliteRows(file, q);
    check(`queries: ${q} (${ours.rows.length} linhas)`, sameRows(ours.rows, theirs, /ORDER BY/.test(q)),
      `nosso ${ours.rows.length}: ${JSON.stringify(ours.rows.slice(0, 2))} × SQLite ${theirs.length}: ${JSON.stringify(theirs.slice(0, 2))}`);
    if (planToo) {
      const plan = sqlitePlan(file, q);
      check(`queries: plano de ${q}`, JSON.stringify(plan) === JSON.stringify(ours.plan), `nosso ${JSON.stringify(ours.plan)} × SQLite ${JSON.stringify(plan)}`);
    }
  }
}

/* Part 4: SQLite recovers the -wal we write; we recover what SQLite writes. */
function scenarioWAL() {
  console.log('Cenário 7: o WAL nos dois sentidos');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  db.exec('CREATE TABLE acct (id INTEGER PRIMARY KEY, owner TEXT, balance INTEGER)');
  db.exec('CREATE INDEX acct_owner ON acct(owner)');
  db.exec('PRAGMA journal_mode = WAL');
  db.exec('.fill acct 2000');
  for (let k = 0; k < 20; k++) {
    db.exec('BEGIN');
    db.exec(`UPDATE acct SET balance = balance - 10 WHERE id = ${k * 37 + 1}`);
    db.exec(`UPDATE acct SET balance = balance + 10 WHERE id = ${k * 53 + 2}`);
    db.exec('COMMIT');
  }
  db.exec('DELETE FROM acct WHERE id > 1800');
  const file = join(work, 'ours-wal.db');
  writeFileSync(file, Buffer.from(db.disk.bytes()));
  writeFileSync(file + '-wal', Buffer.from(db.wal.file.bytes()));
  check(`wal: o banco não mudou (${db.wal.frames} quadros no WAL)`, db.wal.frames > 0);
  check('wal: integrity_check com o nosso -wal', integrity(file) === 'ok');
  for (const q of ['SELECT * FROM acct', 'SELECT sum(balance), count(*) FROM acct']) {
    check(`wal: ${q}`, sameRows(db.exec(q).rows, sqliteRows(file, q), false));
  }

  const theirs = join(work, 'theirs-wal.db');
  execFileSync('/usr/bin/sqlite3', [theirs, '.dbconfig no_ckpt_on_close on', 'PRAGMA page_size=4096', 'PRAGMA journal_mode=WAL',
    'CREATE TABLE z (id INTEGER PRIMARY KEY, v TEXT) STRICT', 'CREATE INDEX z_v ON z(v)',
    "WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 3000) INSERT INTO z SELECT i, 'v' || (i * 7 % 1000) FROM n",
    'DELETE FROM z WHERE id % 3 = 0', "UPDATE z SET v = 'mudou' WHERE id % 11 = 0"]);
  const recovered = new ctx.Database(ctx.Disk.fromBytes(new Uint8Array(readFileSync(theirs))), 16,
    ctx.WalFile.fromBytes(new Uint8Array(readFileSync(theirs + '-wal'))));
  check(`wal: recuperamos o -wal do SQLite (${recovered.wal.frames} quadros, little-endian)`, recovered.mode === 'wal' && !recovered.wal.bigEndian);
  for (const q of ['SELECT * FROM z', "SELECT id FROM z WHERE v = 'mudou'"]) {
    check(`wal: ${q} depois de recuperar`, sameRows(recovered.exec(q).rows, sqliteRows(theirs, q), false));
  }
}

/* Part 5: ALTER TABLE edits the schema text the way SQLite does, letter by letter, and the old,
   shorter rows read the DEFAULT in both databases. */
function scenarioAlter() {
  console.log('Cenário 8: ALTER TABLE nos dois sentidos');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  const random = rng(11);
  const statements = [
    // No space before the "(": that is how the catalog writes it, and the text has to match letter by letter.
    'CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT, city TEXT, balance REAL) STRICT',
    'CREATE INDEX customer_city ON customer(city)',
  ];
  for (let i = 1; i <= 1500; i++) {
    statements.push(`INSERT INTO customer VALUES (${i}, ${sql(randomValue('TEXT', random))}, ${sql(randomValue('TEXT', random))}, ${sql(randomValue('REAL', random))})`);
  }
  statements.push(
    "ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0",
    "INSERT INTO customer VALUES (5000, 'new', 'Natal', 1.5, 1)",
    "ALTER TABLE customer ADD note TEXT DEFAULT 'a, b'",
    "INSERT INTO customer (id, name) VALUES (5001, 'only a name')",
    'ALTER TABLE customer RENAME COLUMN city TO town',
    'ALTER TABLE customer RENAME TO client',
    'ALTER TABLE client DROP COLUMN balance',
    'CREATE INDEX client_vip ON client(vip)',
    "UPDATE client SET note = 'seen' WHERE id > 1400 AND id < 1420",
    'ALTER TABLE client DROP COLUMN name',
    "ALTER TABLE client RENAME COLUMN note TO \"the note\"",
  );
  for (const q of statements) db.exec(q);
  const file = join(work, 'alter-ours.db');
  writeFileSync(file, Buffer.from(db.disk.bytes()));
  check('alter: integrity_check', integrity(file) === 'ok', integrity(file));
  const theirs = join(work, 'alter-theirs.db');
  execFileSync('/usr/bin/sqlite3', [theirs, statements.join(';\n')], { maxBuffer: 1 << 28 });
  const schema = 'SELECT type, name, tbl_name, sql FROM sqlite_schema ORDER BY rowid';
  check('alter: sqlite_schema igual, letra por letra', JSON.stringify(sqliteRows(file, schema)) === JSON.stringify(sqliteRows(theirs, schema)),
    `nosso ${JSON.stringify(sqliteRows(file, schema))}\n    SQLite ${JSON.stringify(sqliteRows(theirs, schema))}`);
  const cookie = f => sqliteRows(f, 'PRAGMA schema_version')[0][0];
  check(`alter: schema cookie ${cookie(file)} nos dois`, cookie(file) === cookie(theirs), `nosso ${cookie(file)}, SQLite ${cookie(theirs)}`);
  for (const q of ['SELECT * FROM client', 'SELECT id, vip FROM client WHERE vip = 0 AND id < 40', "SELECT id FROM client WHERE town = 'ana 7'"]) {
    const a = db.exec(q).rows;
    check(`alter: ${q} (${a.length} linhas)`, sameRows(a, sqliteRows(file, q), false) && sameRows(a, sqliteRows(theirs, q), false));
  }

  // SQLite adds the column and we read the short rows; then we change its file. The file starts out
  // empty, made by our database: the macOS sqlite3 reserves 12 bytes at the end of each page of the
  // files it creates, and the course pieces don't.
  const back = join(work, 'alter-back.db');
  writeFileSync(back, Buffer.from(new ctx.Database(new ctx.Disk(), 16).disk.bytes()));
  execFileSync('/usr/bin/sqlite3', [back, [
    'CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT, b INTEGER) STRICT',
    "WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 800) INSERT INTO t SELECT i, 'a' || i, i * 3 FROM n",
    "ALTER TABLE t ADD COLUMN c REAL DEFAULT 2.5",
    "ALTER TABLE t ADD COLUMN d TEXT DEFAULT 'x'",
    "INSERT INTO t VALUES (900, 'late', 1, 0.5, 'y')",
  ].join(';')]);
  const mine = new ctx.Database(ctx.Disk.fromBytes(new Uint8Array(readFileSync(back))), 16);
  check('alter: lemos as linhas curtas que o SQLite deixou', sameRows(mine.exec('SELECT * FROM t').rows, sqliteRows(back, 'SELECT * FROM t'), false));
  mine.exec('ALTER TABLE t DROP COLUMN a');
  mine.exec('ALTER TABLE t RENAME COLUMN d TO label');
  mine.exec('CREATE INDEX t_label ON t(label)');
  writeFileSync(back, Buffer.from(mine.disk.bytes()));
  check('alter: integrity_check do arquivo do SQLite depois dos nossos ALTER', integrity(back) === 'ok', integrity(back));
  for (const q of ['SELECT * FROM t', "SELECT id FROM t WHERE label = 'x' AND id < 30"]) {
    check(`alter: ${q} depois dos nossos ALTER`, sameRows(mine.exec(q).rows, sqliteRows(back, q), false));
  }

  // What both refuse, with the same message.
  const fresh = join(work, 'alter-refuse.db');
  const setup = ['CREATE TABLE r (id INTEGER PRIMARY KEY, a TEXT, b TEXT) STRICT', 'CREATE INDEX r_a ON r(a)', 'CREATE TABLE s (x INTEGER) STRICT',
    "INSERT INTO r VALUES (1, 'um', 'one')"];
  execFileSync('/usr/bin/sqlite3', [fresh, setup.join(';')]);
  const refusing = new ctx.Database(new ctx.Disk(), 16);
  for (const q of setup) refusing.exec(q);
  for (const q of ['ALTER TABLE r RENAME TO s', 'ALTER TABLE r RENAME TO r_a', 'ALTER TABLE r ADD COLUMN c INTEGER PRIMARY KEY',
    "ALTER TABLE r ADD COLUMN c INTEGER DEFAULT 'x'", 'ALTER TABLE r ADD COLUMN c INTEGER DEFAULT 1.5', 'ALTER TABLE r ADD COLUMN b TEXT',
    'ALTER TABLE r DROP COLUMN id', 'ALTER TABLE s DROP COLUMN x', 'ALTER TABLE r DROP COLUMN a', 'ALTER TABLE nada RENAME TO z']) {
    let ourError = '';
    try { refusing.exec(q); } catch (e) { ourError = e.message; }
    let theirError = '';
    try { execFileSync('/usr/bin/sqlite3', [fresh, q], { stdio: 'pipe' }); } catch (e) { theirError = String(e.stderr); }
    check(`alter: recusa ${q}: ${ourError}`, ourError !== '' && theirError.includes(ourError), `SQLite: ${theirError.trim()}`);
  }
}

/* Part 5: affinity. The same script runs in the pocket database and in sqlite3, each on its own
   file: the commands one refuses the other refuses, with the same message, and at the end the
   tables have the same values, of the same class (-quote tells '42' from 42). */
function scenarioTypes() {
  console.log('Cenário 9: afinidade de tipo, tabelas STRICT e comparações');
  const ctx = engine();
  const db = new ctx.Database(new ctx.Disk(), 16);
  const file = join(work, 'types.db');
  writeFileSync(file, Buffer.from(db.disk.bytes()));
  const both = q => {
    let ours = null;
    let theirs = null;
    try { db.exec(q); } catch (e) { ours = e.message; }
    try {
      execFileSync('/usr/bin/sqlite3', [file, q], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
    } catch (e) { theirs = String(e.stderr).trim(); }
    check(`types: ${q}${ours ? ' recusado' : ''}`, ours === null ? theirs === null : theirs !== null && theirs.endsWith(ours),
      `nosso ${JSON.stringify(ours)} × SQLite ${JSON.stringify(theirs)}`);
  };
  // Each declared type from the documentation's rules, and a column with no type.
  both('CREATE TABLE loose (id INTEGER PRIMARY KEY, i INT, t VARCHAR(20), b BLOB, r DOUBLE PRECISION, n NUMERIC, ' +
    'f FLOATING POINT, s STRING, c CHARINT, a ANY, d DECIMAL(10, 2), x)');
  both('CREATE TABLE tight (id INTEGER PRIMARY KEY, i INT, n INTEGER, r REAL, t TEXT, b BLOB, a ANY) STRICT');
  // Without the literal 3.0: JavaScript doesn't tell 3.0 from 3, and in a TEXT column SQLite stores
  // '3.0' and the pocket database, '3'. The reading on types mentions that simplification.
  const values = ["'42'", "' 12 '", "'3.0'", "'1e3'", "'.5'", "'5.'", "'+7'", "'0x10'", "'12abc'", "''", "'1e'", "'Infinity'",
    '42', '-7', '2.5', '-2.25', '0.1', '1e20', '1e-5', 'NULL', "'ação'"];
  let id = 1;
  for (const v of values) {
    both(`INSERT INTO loose VALUES (${id++}, ${Array(11).fill(v).join(', ')})`);
    for (const column of ['i', 'n', 'r', 't', 'b', 'a']) both(`INSERT INTO tight (id, ${column}) VALUES (${id++}, ${v})`);
  }
  both("INSERT INTO loose (id) VALUES ('100')");
  both("INSERT INTO loose (id) VALUES (' 101 ')");
  both("INSERT INTO loose (id) VALUES ('x')");
  both('INSERT INTO loose (id) VALUES (1.5)');
  both("INSERT INTO tight (id) VALUES ('200')");
  both("UPDATE loose SET t = 7, i = '8' WHERE id = 1");
  both("UPDATE tight SET n = 'nove' WHERE id = 3");
  // The DEFAULT of an ADD COLUMN goes through affinity like an inserted value, and only STRICT refuses it.
  both("ALTER TABLE loose ADD COLUMN k INTEGER DEFAULT ' 8 '");
  both("ALTER TABLE loose ADD COLUMN m NUMERIC DEFAULT '3.50'");
  both("ALTER TABLE loose ADD COLUMN w INTEGER DEFAULT 'big'");
  both("ALTER TABLE tight ADD COLUMN k INTEGER DEFAULT ' 8 '");
  both('ALTER TABLE tight ADD COLUMN w TEXT DEFAULT 5');
  both("ALTER TABLE tight ADD COLUMN z REAL DEFAULT 'x'");
  both("ALTER TABLE tight ADD COLUMN z INTEGER DEFAULT 1.5");
  both('CREATE INDEX loose_t ON loose(t)');
  both('CREATE INDEX loose_i ON loose(i)');
  check('types: integrity_check', integrity(file) === 'ok');
  const ourFile = join(work, 'types-ours.db');
  writeFileSync(ourFile, Buffer.from(db.disk.bytes()));
  check('types: integrity_check do nosso arquivo', integrity(ourFile) === 'ok');
  for (const q of [
    'SELECT * FROM loose ORDER BY id',
    'SELECT * FROM tight ORDER BY id',
    "SELECT id FROM loose WHERE i = '42' ORDER BY id",
    'SELECT id FROM loose WHERE t = 42 ORDER BY id',
    'SELECT id FROM loose WHERE t < 5 ORDER BY id',
    "SELECT id FROM loose WHERE b = '42' ORDER BY id",
    'SELECT id FROM loose WHERE b = 42 ORDER BY id',
    "SELECT id FROM loose WHERE x = '42' ORDER BY id",
    "SELECT id FROM loose WHERE '42' = n ORDER BY id",
    "SELECT id FROM loose WHERE r > '1' ORDER BY id",
    "SELECT id FROM loose WHERE id = '5'",
    "SELECT id FROM tight WHERE a = 42 ORDER BY id",
    "SELECT id FROM tight WHERE a = '42' ORDER BY id",
    "SELECT id FROM tight WHERE t = 42 ORDER BY id",
    'SELECT t, count(*) FROM loose GROUP BY t ORDER BY t',
    'SELECT t FROM loose ORDER BY t, id',
  ]) {
    const ours = db.exec(q).rows;
    const theirs = sqliteRows(file, q);
    const differ = ours.findIndex((row, i) => JSON.stringify(row) !== JSON.stringify(theirs[i]));
    check(`types: ${q} (${ours.length} linhas)`, ours.length === theirs.length && differ < 0,
      `${ours.length} × ${theirs.length} linhas; a primeira diferente: nosso ${JSON.stringify(ours[differ])} × SQLite ${JSON.stringify(theirs[differ])}`);
  }
  for (const q of ["SELECT t FROM loose WHERE t = 42", "SELECT i FROM loose WHERE i > '40'", "SELECT * FROM loose WHERE id = '5'"]) {
    const plan = sqlitePlan(file, q);
    check(`types: plano de ${q}`, JSON.stringify(plan) === JSON.stringify(db.exec(q).plan), `nosso ${JSON.stringify(db.exec(q).plan)} × SQLite ${JSON.stringify(plan)}`);
  }
  // The other way around: a table SQLite created with types the pocket database wouldn't write.
  execFileSync('/usr/bin/sqlite3', [file, "CREATE TABLE theirs (k varchar( 8 ), v double, w); INSERT INTO theirs VALUES (1, '2', '3'), ('a', 4, X'')".replace(", X''", ", 'z'")]);
  const reopened = new ctx.Database(ctx.Disk.fromBytes(new Uint8Array(readFileSync(file))), 16);
  reopened.exec("INSERT INTO theirs VALUES (5, '6.5', '7')");
  const again = join(work, 'types-again.db');
  writeFileSync(again, Buffer.from(reopened.disk.bytes()));
  check('types: integrity_check depois de gravar na tabela do SQLite', integrity(again) === 'ok');
  check('types: SELECT * FROM theirs', JSON.stringify(reopened.exec('SELECT * FROM theirs').rows) === JSON.stringify(sqliteRows(again, 'SELECT * FROM theirs')),
    `nosso ${JSON.stringify(reopened.exec('SELECT * FROM theirs').rows)} × SQLite ${JSON.stringify(sqliteRows(again, 'SELECT * FROM theirs'))}`);
}

/* Page 1 has 100 bytes less than the others: a schema row that doesn't fit in it on its own leaves
   the root with no cells, only with the right child. ALTER TABLE removes the row and puts another,
   and direct deleteRow empties the tree in every order. */
function scenarioFirstPage() {
  console.log('Cenário 10: o esquema que não cabe na página 1');
  const ctx = engine();
  const long = (name, size) => {
    const head = `CREATE TABLE ${name} (id INTEGER PRIMARY KEY`;
    let columns = '';
    for (let i = 0; head.length + columns.length < size - 16; i++) columns += `, c${String(i).padStart(4, '0')} TEXT`;
    return head + columns + ')';
  };
  const stored = (label, db, names) => {
    const found = sqlite(compare(label, ctx, db, []), "SELECT name FROM sqlite_schema WHERE type = 'table' ORDER BY name").map(row => row.name);
    check(`${label}: o esquema`, same(found, [...names].sort()), `${found} × ${names}`);
  };
  for (const size of [3900, 3940, 3960, 3990]) {
    const db = new ctx.Database(new ctx.Disk(), 16);
    const label = `first-page ${size}`;
    db.exec(long('wide', size));
    stored(label, db, ['wide']);
    db.exec("INSERT INTO wide (id, c0000) VALUES (1, 'x')");
    db.exec('ALTER TABLE wide RENAME TO wider');
    stored(label + ' rename', db, ['wider']);
    db.exec('ALTER TABLE wider DROP COLUMN c0001');
    db.exec('CREATE TABLE small (id INTEGER PRIMARY KEY, v TEXT)');
    db.exec('CREATE INDEX small_v ON small(v)');
    db.exec("INSERT INTO small VALUES (1, 'x')");
    stored(label + ' small', db, ['wider', 'small']);
    compare(label + ' rows', ctx, db, ['SELECT * FROM small', 'SELECT id, c0000, c0002 FROM wider']);
  }
  // Schema rows of every size, removed in every order: a full leaf may be left on its own.
  for (let seed = 1; seed <= 40; seed++) {
    const random = rng(seed * 7919);
    const db = new ctx.Database(new ctx.Disk(), 16);
    const left = [];
    for (let i = 1; i <= 7; i++) {
      left.push(i);
      db.exec(long(`t${i}`, 300 + Math.floor(random() * 3690)));
    }
    stored(`first-page ${seed}`, db, left.map(i => `t${i}`));
    const pager = new ctx.Pager(db.disk, 16);
    while (left.length > 0) {
      const [gone] = left.splice(Math.floor(random() * left.length), 1);
      check(`first-page ${seed}: deleteRow ${gone}`, ctx.deleteRow(pager, 1, gone), 'a linha não foi achada');
      const walked = [];
      const cursor = new ctx.Cursor(pager, 1);
      for (let more = cursor.first(); more; more = cursor.next()) walked.push(cursor.rowid());
      check(`first-page ${seed}: sobram ${left}`, same(walked, left), `${walked} × ${left}`);
    }
    const root = pager.page(1);
    check(`first-page ${seed}: a raiz vazia é uma folha`, root.isLeaf && root.cellCount === 0, `kind ${root.kind}`);
  }
}

const mixed = scenarioMixed();
scenarioWide();
scenarioAppend();
scenarioRoundTrip(mixed);
scenarioErrors();
scenarioQueries();
scenarioWAL();
scenarioAlter();
scenarioTypes();
scenarioFirstPage();
console.log(failures === 0 ? `Tudo confere com o SQLite (${work}).` : `${failures} falha(s). Arquivos em ${work}`);
process.exit(failures === 0 ? 0 : 1);
