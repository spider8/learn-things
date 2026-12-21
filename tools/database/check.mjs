// Roda os testes de um checkpoint do banco no Node, sem o app: contra a solução (o trecho dele
// em pieces.ts) e contra o código inicial. A solução precisa passar em tudo; o código inicial,
// falhar em quase tudo.
//
//   node tools/database/check.mjs varint                 resumo
//   node tools/database/check.mjs varint -v              passos de cada teste
//   node tools/database/check.mjs varint arquivo.ts      testa um arquivo qualquer no lugar do aluno
//   node tools/database/check.mjs tree/insert            um checkpoint da parte 2, a árvore
//   node tools/database/check.mjs query/planner          da parte 3; crash/wal, da parte 4
//   node tools/database/check.mjs closer/affinity        da parte 5; closer/alter e closer/shm também

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

// O conteúdo do curso, em Resources/database.
const root = join(dirname(fileURLToPath(import.meta.url)), '../../Resources/database');
const read = (...p) => readFileSync(join(root, ...p), 'utf8');

const args = process.argv.slice(2);
const verbose = args.includes('-v');
const langIdx = args.indexOf('--lang');
const lang = langIdx >= 0 && args[langIdx + 1] ? args[langIdx + 1] : 'en';
const positional = args.filter((a, i) => a !== '-v' && i !== langIdx && (langIdx < 0 || i !== langIdx + 1));
const [id, custom] = positional;
if (!id) {
  console.error('usage: node tools/database/check.mjs <checkpoint> [-v] [--lang en|pt] [file.ts]');
  process.exit(2);
}

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('../shared/js/sucrase.js'), compiler);
const strip = code => compiler.__tsStrip(code);

/* "tree/insert" mora em Resources/database/<lang>/tree/checkpoints/insert; "varint", sem parte, na
   raiz do idioma. A solução de cada checkpoint é o trecho do marcador dele no arquivo de referência
   que o tem: pieces.ts (1 a 8), query.ts (9 a 12), wal.ts (13 a 16), closer.ts (17), alter.ts (18),
   shm.ts (19). */
const [part, name] = id.includes('/') ? id.split('/') : [null, id];
const folder = part ? [part, 'checkpoints', name] : ['checkpoints', name];
const meta = JSON.parse(read(lang, ...folder, 'checkpoint.json'));
const ENGINE = ['kernel.ts', 'pieces.ts', 'sql.ts', 'query.ts', 'wal.ts', 'closer.ts', 'alter.ts', 'shm.ts', 'commands.ts', 'processes.ts', 'reference.ts'];

/* O mesmo recorte que o app mostra como solução. */
function solution(number) {
  const reference = ENGINE.map(f => read('js/' + f)).find(text => new RegExp(`/\\* -+ Checkpoint ${number} -+ \\*/\\n`).test(text)) ?? '';
  const marks = [...reference.matchAll(/\/\* -+ Checkpoint (\d+) -+ \*\/\n/g)];
  const i = marks.findIndex(m => Number(m[1]) === number);
  if (i < 0) throw new Error('a referência não tem o Checkpoint ' + number);
  const end = i + 1 < marks.length ? marks[i + 1].index : reference.length;
  return reference.slice(marks[i].index + marks[i][0].length, end).trim() + '\n';
}

/* Igual ao PieceRunner.wrap do app: o cabeçalho fica na linha 1 do aluno, e o arquivo devolve
   as peças com os nomes de __reference. */
function wrapUser(js, names) {
  const exports = names.map(n => `${n}:typeof ${n}==="undefined"?undefined:${n}`).join(',');
  return '__user.push((function(){"use strict";const console=__tests.console;' + js + '\n;return{' + exports + '};})());';
}

function suite(label, code) {
  const ctx = vm.createContext({});
  for (const file of ENGINE) vm.runInContext(strip(read('js/' + file)), ctx, { filename: file });
  vm.runInContext(strip(read('../shared/js/harness.ts')), ctx, { filename: 'harness.ts' });
  vm.runInContext('(function(){' + strip(read(lang, ...folder, 'tests.ts')) + '\n})();', ctx, { filename: 'tests.ts' });
  vm.runInContext('var __user = [];', ctx);
  try {
    vm.runInContext(wrapUser(strip(code), vm.runInContext('Object.keys(__reference)', ctx)), ctx, { filename: `user/${folder.at(-1)}.ts`, timeout: 2000 });
  } catch (e) {
    console.log(`${label}: não carrega: ${e.message}`);
    return [];
  }
  const runs = [];
  for (let i = 0; i < ctx.__tests.count(); i++) {
    ctx.__index = i;
    ctx.__own = meta.pieces;
    try {
      runs.push(JSON.parse(vm.runInContext(`__tests.run(__index, __user, __own, ${JSON.stringify(lang)})`, ctx, { timeout: 2000 })));
    } catch (e) {
      runs.push({ name: JSON.parse(ctx.__tests.names())[i], passed: false, steps: [], logs: [], timeout: String(e.message) });
    }
  }
  const passed = runs.filter(r => r.passed).length;
  console.log(`${label}: ${passed} de ${runs.length} testes passam`);
  for (const r of runs) {
    const failed = r.steps.find(s => !s.ok);
    let why = '';
    if (r.timeout) why = '  (prazo: ' + r.timeout + ')';
    else if (failed) why = '  ' + failed.label + (failed.error ? ' → ' + failed.error + (failed.at ? ` [linha ${failed.at.line}]` : '') : ` → ${failed.actual}, esperado ${failed.expected}`);
    console.log(`  ${r.passed ? '✓' : '✗'} ${r.name}${r.passed ? '' : why}`);
    if (verbose) for (const s of r.steps) console.log(`      ${s.ok ? '·' : '✗'} ${s.kind === 'do' ? '' : 'confere '}${s.label}${s.kind === 'expect' ? ' = ' + s.actual : ''}${s.snap !== undefined ? '  foto ' + JSON.stringify(s.snap) + ' ref ' + JSON.stringify(s.ref) : ''}`);
  }
  return runs;
}

if (custom) {
  suite('arquivo', readFileSync(custom, 'utf8'));
} else {
  const ref = suite('solução', solution(meta.number));
  const starter = suite('código inicial', read(lang, ...folder, 'starter.ts'));
  const bad = ref.filter(r => !r.passed).length;
  if (bad) {
    console.log(`\nERRO: a solução falha em ${bad} teste(s).`);
    process.exit(1);
  }
  if (starter.every(r => r.passed)) {
    console.log('\nERRO: o código inicial já passa em tudo.');
    process.exit(1);
  }
}
