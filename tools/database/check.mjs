// Runs the tests of a database checkpoint in Node, without the app: against the solution (its
// snippet in pieces.ts) and against the starting code. The solution has to pass everything; the
// starting code has to fail almost everything.
//
//   node tools/database/check.mjs varint                 summary
//   node tools/database/check.mjs varint -v              steps of each test
//   node tools/database/check.mjs varint file.ts         tests any file in place of the learner's
//   node tools/database/check.mjs tree/insert            a checkpoint of part 2, the tree
//   node tools/database/check.mjs query/planner          of part 3; crash/wal, of part 4
//   node tools/database/check.mjs closer/affinity        of part 5; closer/alter and closer/shm too

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

// The course content, in Resources/database.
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

/* "tree/insert" lives in Resources/database/<lang>/tree/checkpoints/insert; "varint", with no part,
   at the language's root. Each checkpoint's solution is the snippet of its marker in the reference
   file that has it: pieces.ts (1 to 8), query.ts (9 to 12), wal.ts (13 to 16), closer.ts (17),
   alter.ts (18), shm.ts (19). */
const [part, name] = id.includes('/') ? id.split('/') : [null, id];
const folder = part ? [part, 'checkpoints', name] : ['checkpoints', name];
const meta = JSON.parse(read(lang, ...folder, 'checkpoint.json'));
const ENGINE = ['kernel.ts', 'pieces.ts', 'sql.ts', 'query.ts', 'wal.ts', 'closer.ts', 'alter.ts', 'shm.ts', 'commands.ts', 'processes.ts', 'reference.ts'];

/* The same cut the app shows as the solution. */
function solution(number) {
  const reference = ENGINE.map(f => read('js/' + f)).find(text => new RegExp(`/\\* -+ Checkpoint ${number} -+ \\*/\\n`).test(text)) ?? '';
  const marks = [...reference.matchAll(/\/\* -+ Checkpoint (\d+) -+ \*\/\n/g)];
  const i = marks.findIndex(m => Number(m[1]) === number);
  if (i < 0) throw new Error('the reference has no Checkpoint ' + number);
  const end = i + 1 < marks.length ? marks[i + 1].index : reference.length;
  return reference.slice(marks[i].index + marks[i][0].length, end).trim() + '\n';
}

/* Same as the app's PieceRunner.wrap: the header stays on the learner's line 1, and the file
   returns the pieces with the names from __reference. */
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
    console.log(`${label}: does not load: ${e.message}`);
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
  console.log(`${label}: ${passed} of ${runs.length} tests pass`);
  for (const r of runs) {
    const failed = r.steps.find(s => !s.ok);
    let why = '';
    if (r.timeout) why = '  (prazo: ' + r.timeout + ')';
    else if (failed) why = '  ' + failed.label + (failed.error ? ' → ' + failed.error + (failed.at ? ` [line ${failed.at.line}]` : '') : ` → ${failed.actual}, expected ${failed.expected}`);
    console.log(`  ${r.passed ? '✓' : '✗'} ${r.name}${r.passed ? '' : why}`);
    if (verbose) for (const s of r.steps) console.log(`      ${s.ok ? '·' : '✗'} ${s.kind === 'do' ? '' : 'confere '}${s.label}${s.kind === 'expect' ? ' = ' + s.actual : ''}${s.snap !== undefined ? '  foto ' + JSON.stringify(s.snap) + ' ref ' + JSON.stringify(s.ref) : ''}`);
  }
  return runs;
}

if (custom) {
  suite('arquivo', readFileSync(custom, 'utf8'));
} else {
  const ref = suite('solution', solution(meta.number));
  const starter = suite('starting code', read(lang, ...folder, 'starter.ts'));
  const bad = ref.filter(r => !r.passed).length;
  if (bad) {
    console.log(`\nERROR: the solution fails ${bad} test(s).`);
    process.exit(1);
  }
  if (starter.every(r => r.passed)) {
    console.log('\nERROR: the starting code already passes everything.');
    process.exit(1);
  }
}
