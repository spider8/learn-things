// Confere o banco de bolso de referência contra o SQLite do macOS: cenários com milhares de
// inserções e remoções em ordem embaralhada, e depois de cada um o arquivo passa pelo
// `PRAGMA integrity_check` e as consultas dão o mesmo resultado nos dois bancos. Também faz a
// volta: o SQLite escreve no arquivo e o banco de bolso lê o que ele escreveu.
//
//   node tools/database/conform.mjs          todos os cenários
//   node tools/database/conform.mjs -v       com o que cada passo fez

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
  for (const file of ["kernel.ts", "pieces.ts", "commands.ts"]) {
    vm.runInContext(strip(read('database/js/' + file)), ctx, { filename: file });
  }
  // Classes do topo de um script não viram propriedades do objeto global; o var sim.
  vm.runInContext('var __api = { Database, Disk, Header, getU32 };', ctx);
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

/* Gerador com semente: o mesmo cenário em toda execução. */
function rng(seed) {
  return () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
}

const sql = v => (v === null ? 'NULL' : typeof v === 'number' ? String(v) : `'${v.replace(/'/g, "''")}'`);
const canonical = rows => rows.map(r => JSON.stringify(r)).sort();
const same = (a, b) => JSON.stringify(canonical(a)) === JSON.stringify(canonical(b));

/* As linhas de uma consulta nossa como objetos, para comparar com o -json do SQLite. */
function ours(db, query) {
  const result = db.exec(query);
  return result.rows.map(row => Object.fromEntries(result.columns.map((c, i) => [c, row[i]])));
}

/* Grava o arquivo, confere a integridade e compara as consultas nos dois bancos. */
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

/* ---------- Cenários ---------- */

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
  const free = ctx.getU32(db.pager.page(1).data, ctx.Header.FREELIST_COUNT);
  check(`wide: a lista de livres devolveu páginas (${free} livres, ${db.pager.pageCount} no arquivo)`, free < db.pager.pageCount);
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
  check(`append: plano "${plan}"`, plan === 'SEARCH evento USING INDEX evento_tipo (tipo=?)');
}

/* A volta: o SQLite muda o arquivo e o nosso banco lê. */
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
  db.exec('CREATE TABLE t (id INTEGER PRIMARY KEY, n INTEGER, s TEXT)');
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
}

const mixed = scenarioMixed();
scenarioWide();
scenarioAppend();
scenarioRoundTrip(mixed);
scenarioErrors();
console.log(failures === 0 ? `Tudo confere com o SQLite (${work}).` : `${failures} falha(s). Arquivos em ${work}`);
process.exit(failures === 0 ? 0 : 1);
