// What check.mjs and wrong.mjs share: each checkpoint's solution (its snippet in pieces.ts, as the
// app cuts it) and the run of a checkpoint's tests with a file in place of the learner's.

import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import { read, root, strip } from './engine.mjs';

const here = dirname(fileURLToPath(import.meta.url));

export const PARTS = ['text', 'keys', 'grammar', 'history'];
const pieces = read('js', 'pieces.ts');
const compiled = ['kernel.ts', 'pieces.ts', 'vimcases.ts', 'testkit.ts', 'reference.ts'].map(f => [f, strip(read('js', f))]);
const harness = strip(read('..', 'shared', 'js', 'harness.ts'));

export function solution(number) {
  const marks = [...pieces.matchAll(/\/\* -+ Checkpoint (\d+) -+ \*\/\n/g)];
  const i = marks.findIndex(m => Number(m[1]) === number);
  if (i < 0) throw new Error('a referência não tem o Checkpoint ' + number);
  const end = i + 1 < marks.length ? marks[i + 1].index : pieces.length;
  return pieces.slice(marks[i].index + marks[i][0].length, end).trim() + '\n';
}

function wrapUser(js, names) {
  const exports = names.map(n => `${n}:typeof ${n}==="undefined"?undefined:${n}`).join(',');
  return '__user.push((function(){"use strict";const console=__tests.console;' + js + '\n;return{' + exports + '};})());';
}

export function suite(dir, lang, meta, code) {
  const ctx = vm.createContext({});
  for (const [name, js] of compiled) vm.runInContext(js, ctx, { filename: name });
  vm.runInContext(harness, ctx, { filename: 'harness.ts' });
  vm.runInContext('(function(){' + strip(readFileSync(join(dir, 'tests.ts'), 'utf8')) + '\n})();', ctx, { filename: 'tests.ts' });
  vm.runInContext('var __user = [];', ctx);
  try {
    vm.runInContext(wrapUser(strip(code), vm.runInContext('Object.keys(__reference)', ctx)), ctx, { filename: 'user/x.ts', timeout: 2000 });
  } catch (e) {
    return { error: 'não carrega: ' + e.message, runs: [] };
  }
  const runs = [];
  for (let i = 0; i < ctx.__tests.count(); i++) {
    ctx.__index = i;
    ctx.__own = meta.pieces;
    const started = Date.now();
    try {
      const run = JSON.parse(vm.runInContext(`__tests.run(__index, __user, __own, ${JSON.stringify(lang)})`, ctx, { timeout: 3000 }));
      run.ms = Date.now() - started;
      runs.push(run);
    } catch (e) {
      runs.push({ name: JSON.parse(ctx.__tests.names())[i], passed: false, steps: [], logs: [], timeout: String(e.message) });
    }
  }
  return { runs };
}


/* The content's checkpoints, in the order of the parts: { part, id, meta, dir(lang) }. */
export function checkpoints() {
  const out = [];
  for (const part of PARTS) {
    const base = join(here, 'content', part);
    if (!existsSync(base)) continue;
    for (const id of readdirSync(base)) {
      if (id === 'readings' || !existsSync(join(base, id, 'meta.json'))) continue;
      const meta = JSON.parse(readFileSync(join(base, id, 'meta.json'), 'utf8'));
      out.push({ part, id, meta, dir: lang => join(root, lang, part, 'checkpoints', id) });
    }
  }
  return out.sort((a, b) => a.meta.number - b.meta.number);
}
