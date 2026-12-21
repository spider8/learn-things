// O que tests.mjs, check.mjs e wrong.mjs dividem: as peças de referência carregadas no Node como o
// app as carrega no JavaScriptCore, a solução de cada checkpoint (o trecho dela em pieces.ts, como
// o app corta) e a rodada dos testes de um checkpoint com um arquivo no lugar do aluno.

import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

export const repo = join(dirname(fileURLToPath(import.meta.url)), '../..');
export const root = join(repo, 'Resources/projection');
export const PARTS = ['plane', 'tilt', 'volume', 'camera', 'board'];
/* A ordem em que o app carrega os scripts antes do harness. */
export const SCRIPTS = ['kernel.ts', 'pieces.ts', 'reference.ts', 'testkit.ts'];

const read = (...path) => readFileSync(join(root, ...path), 'utf8');

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('../shared/js/sucrase.js'), compiler);
export const strip = code => compiler.__tsStrip(code);

const pieces = read('js', 'pieces.ts');
const compiled = SCRIPTS.map(name => [name, strip(read('js', name))]);
const harness = strip(read('..', 'shared', 'js', 'harness.ts'));

/* O trecho do checkpoint em pieces.ts, com os comentários `// en:` e `// pt:` só do idioma. */
export function solution(number, lang) {
  const marks = [...pieces.matchAll(/\/\* -+ Checkpoint (\d+) -+ \*\/\n/g)];
  const i = marks.findIndex(mark => Number(mark[1]) === number);
  if (i < 0) throw new Error('a referência não tem o Checkpoint ' + number);
  const end = i + 1 < marks.length ? marks[i + 1].index : pieces.length;
  const other = lang === 'en' ? 'pt' : 'en';
  return pieces
    .slice(marks[i].index + marks[i][0].length, end)
    .trim()
    .split('\n')
    .filter(line => !new RegExp(`^\\s*// ${other}:`).test(line))
    .map(line => line.replace(new RegExp(`^(\\s*)// ${lang}: ?`), '$1// '))
    .join('\n') + '\n';
}

function wrapUser(js, names) {
  const exports = names.map(name => `${name}:typeof ${name}==="undefined"?undefined:${name}`).join(',');
  return '__user.push((function(){"use strict";const console=__tests.console;' + js + '\n;return{' + exports + '};})());';
}

export function suite(dir, lang, meta, code) {
  const ctx = vm.createContext({});
  for (const [name, js] of compiled) vm.runInContext(js, ctx, { filename: name });
  vm.runInContext(harness, ctx, { filename: 'harness.ts' });
  ctx.__tests.setLang(lang);
  vm.runInContext('(function(){' + strip(readFileSync(join(dir, 'tests.ts'), 'utf8')) + '\n})();', ctx, { filename: 'tests.ts' });
  vm.runInContext('var __user = [];', ctx);
  try {
    vm.runInContext(wrapUser(strip(code), vm.runInContext('Object.keys(__reference)', ctx)), ctx, { filename: 'user/x.ts', timeout: 2000 });
  } catch (e) {
    return { error: 'não carrega: ' + e.message, runs: [] };
  }
  const names = JSON.parse(ctx.__tests.names());
  const runs = names.map((name, index) => {
    ctx.__index = index;
    ctx.__own = meta.pieces;
    try {
      return JSON.parse(vm.runInContext(`__tests.run(__index, __user, __own, ${JSON.stringify(lang)})`, ctx, { timeout: 3000 }));
    } catch (e) {
      return { name, passed: false, steps: [], logs: [], timeout: String(e.message) };
    }
  });
  return { runs };
}

/* Os checkpoints, na ordem do curso: { part, id, meta, dir(lang) }. O meta é o checkpoint.json em
   inglês. */
export function checkpoints() {
  const out = [];
  for (const part of PARTS) {
    const base = join(root, 'en', part, 'checkpoints');
    if (!existsSync(base)) continue;
    for (const id of readdirSync(base)) {
      const file = join(base, id, 'checkpoint.json');
      if (!existsSync(file)) continue;
      out.push({ part, id, meta: JSON.parse(readFileSync(file, 'utf8')), dir: lang => join(root, lang, part, 'checkpoints', id) });
    }
  }
  return out.sort((a, b) => a.meta.number - b.meta.number);
}
