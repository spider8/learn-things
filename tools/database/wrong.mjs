// Applies each wrong answer in Tests/DatabaseCoreTests/WrongAnswers.json to the checkpoint's
// solution (its snippet in pieces.ts) and checks, with the same harness as check.mjs, that at least
// one test fails, in English and in Portuguese. A wrong answer that passes everything means a test
// is missing.
//
//   node tools/database/wrong.mjs            all of them
//   node tools/database/wrong.mjs -v         with the test that caught each one
//   node tools/database/wrong.mjs record     only those of one checkpoint
//   node tools/database/wrong.mjs --lang pt  only in one language

import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const repo = join(dirname(fileURLToPath(import.meta.url)), '../..');
const root = join(repo, 'Resources/database');
const read = (...p) => readFileSync(join(root, ...p), 'utf8');

const args = process.argv.slice(2);
const verbose = args.includes('-v');
const langIdx = args.indexOf('--lang');
const only = args.find((a, i) => !a.startsWith('-') && i !== langIdx + 1);
const languages = langIdx >= 0 ? [args[langIdx + 1]] : ['en', 'pt'];

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('../shared/js/sucrase.js'), compiler);
const stripped = new Map();
const strip = code => {
  if (!stripped.has(code)) stripped.set(code, compiler.__tsStrip(code));
  return stripped.get(code);
};

const files = ['kernel.ts', 'pieces.ts', 'sql.ts', 'query.ts', 'wal.ts', 'closer.ts', 'alter.ts', 'shm.ts', 'commands.ts', 'processes.ts', 'reference.ts'];
const engine = files
  .map(f => ['js/' + f, strip(read('js/' + f))])
  .concat([['../shared/js/harness.ts', strip(read('../shared/js/harness.ts'))]]);

/* "record" lives in <lang>/checkpoints/record; "cursor", in <lang>/tree/checkpoints/cursor; parts
   3, 4 and 5, in query/, crash/ and closer/. */
function folder(id) {
  for (const part of [[], ['tree'], ['query'], ['crash'], ['closer']]) {
    if (existsSync(join(root, 'en', ...part, 'checkpoints', id))) return [...part, 'checkpoints', id];
  }
  throw new Error(`o checkpoint ${id} não existe`);
}

/* The same cut as check.mjs and the app, in the part's reference file. */
function solution(number) {
  const reference = files.map(f => read('js/' + f)).find(text => new RegExp(`/\\* -+ Checkpoint ${number} -+ \\*/\\n`).test(text)) ?? '';
  const marks = [...reference.matchAll(/\/\* -+ Checkpoint (\d+) -+ \*\/\n/g)];
  const i = marks.findIndex(m => Number(m[1]) === number);
  if (i < 0) throw new Error('a referência não tem o Checkpoint ' + number);
  const end = i + 1 < marks.length ? marks[i + 1].index : reference.length;
  return reference.slice(marks[i].index + marks[i][0].length, end).trim() + '\n';
}

function wrapUser(js, names) {
  const exports = names.map(n => `${n}:typeof ${n}==="undefined"?undefined:${n}`).join(',');
  return '__user.push((function(){"use strict";const console=__tests.console;' + js + '\n;return{' + exports + '};})());';
}

/* Runs the tests up to the first one that fails. Returns its name, or null if all pass. */
function firstFailure(lang, place, meta, code) {
  const ctx = vm.createContext({});
  for (const [filename, js] of engine) vm.runInContext(js, ctx, { filename });
  vm.runInContext('(function(){' + strip(read(lang, ...place, 'tests.ts')) + '\n})();', ctx, { filename: 'tests.ts' });
  vm.runInContext('var __user = [];', ctx);
  try {
    vm.runInContext(wrapUser(strip(code), vm.runInContext('Object.keys(__reference)', ctx)), ctx, { filename: `user/${place.at(-1)}.ts`, timeout: 2000 });
  } catch (e) {
    return `não carrega: ${e.message}`;
  }
  const names = JSON.parse(ctx.__tests.names());
  for (let i = 0; i < names.length; i++) {
    ctx.__index = i;
    ctx.__own = meta.pieces;
    try {
      const run = JSON.parse(vm.runInContext(`__tests.run(__index, __user, __own, ${JSON.stringify(lang)})`, ctx, { timeout: 2000 }));
      if (!run.passed) return run.name;
    } catch (e) {
      return `${names[i]} (prazo: ${e.message})`;
    }
  }
  return null;
}

const answers = JSON.parse(readFileSync(join(repo, 'Tests/DatabaseCoreTests/WrongAnswers.json'), 'utf8'));
let problems = 0;
let checked = 0;
for (const answer of answers) {
  if (only && answer.checkpoint !== only) continue;
  checked++;
  const place = folder(answer.checkpoint);
  const meta = JSON.parse(read('en', ...place, 'checkpoint.json'));
  const code = solution(meta.number);
  const found = code.split(answer.find).length - 1;
  if (found !== 1) {
    problems++;
    console.log(`✗ ${answer.checkpoint}: ${answer.mistake}\n    o trecho aparece ${found} vez(es) na solução, e não 1: ${JSON.stringify(answer.find)}`);
    continue;
  }
  const wrong = code.replace(answer.find, () => answer.replace);
  const caught = languages.map(lang => [lang, firstFailure(lang, place, meta, wrong)]);
  const missed = caught.filter(([, name]) => name === null).map(([lang]) => lang);
  if (missed.length > 0) {
    problems++;
    console.log(`✗ ${answer.checkpoint}: ${answer.mistake}\n    passa em todos os testes (${missed.join(', ')})`);
  } else if (verbose) {
    console.log(`✓ ${answer.checkpoint}: ${answer.mistake}\n    ${caught.map(([lang, name]) => `${lang}: ${name}`).join('\n    ')}`);
  }
}

console.log(problems === 0
  ? `${checked} respostas erradas, todas pegas pelos testes (${languages.join(", ")}).`
  : `\n${problems} de ${checked} com problema.`);
process.exit(problems === 0 ? 0 : 1);
