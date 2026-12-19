// Roda os testes dos checkpoints do editor no Node, sem o app, contra a solução (o trecho dela em
// pieces.ts) e contra o código inicial, nos dois idiomas. A solução precisa passar em tudo, com
// pelo menos 6 testes; o código inicial, falhar em quase tudo, sempre numa conferência.
//
//   node tools/editor/check.mjs                 todos os checkpoints
//   node tools/editor/check.mjs words grammar   só esses (o id ou a parte)
//   node tools/editor/check.mjs words -v        com os passos de cada teste
//   node tools/editor/check.mjs words --file x.ts   um arquivo qualquer no lugar do aluno

import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkpoints, solution, suite } from './suite.mjs';

const here = dirname(fileURLToPath(import.meta.url));
execFileSync('node', [join(here, 'split.mjs')], { stdio: 'inherit' });

const args = process.argv.slice(2);
const verbose = args.includes('-v');
const fileAt = args.indexOf('--file');
const custom = fileAt >= 0 ? readFileSync(args[fileAt + 1], 'utf8') : null;
const wanted = args.filter((a, i) => !a.startsWith('-') && (fileAt < 0 || i !== fileAt + 1));

function report(label, result) {
  if (result.error) {
    console.log(`  ${label}: ${result.error}`);
    return;
  }
  const passed = result.runs.filter(r => r.passed).length;
  console.log(`  ${label}: ${passed} de ${result.runs.length}`);
  for (const r of result.runs) {
    const failed = r.steps.find(s => !s.ok);
    let why = '';
    if (r.timeout) why = '  (prazo: ' + r.timeout + ')';
    else if (failed) why = `  [${failed.kind}] ${failed.label}` + (failed.error ? ' → ' + failed.error : ` → ${failed.actual}, esperado ${failed.expected}`);
    const slow = r.ms > 300 ? `  (${r.ms} ms)` : '';
    if (verbose || !r.passed || slow) console.log(`    ${r.passed ? '✓' : '✗'} ${r.name}${r.passed ? '' : why}${slow}`);
    if (verbose) for (const s of r.steps) console.log(`        ${s.ok ? '·' : '✗'} ${s.kind === 'do' ? '' : '= '}${s.label}${s.kind === 'expect' ? ' → ' + s.actual : ''}`);
  }
}

let problems = 0;
for (const { part, id, meta, dir: folder } of checkpoints()) {
  if (wanted.length && !wanted.includes(id) && !wanted.includes(part)) continue;
  for (const lang of ['en', 'pt']) {
    const dir = folder(lang);
    console.log(`${part}/${id} [${lang}]`);
    if (custom) {
      report('arquivo', suite(dir, lang, meta, custom));
      continue;
    }
    const ref = suite(dir, lang, meta, solution(meta.number));
    report('solução', ref);
    const start = suite(dir, lang, meta, readFileSync(join(dir, 'starter.ts'), 'utf8'));
    report('código inicial', start);
    const bad = [];
    if (ref.error || ref.runs.some(r => !r.passed)) bad.push('a solução falha');
    if (ref.runs.length < 6) bad.push(`só ${ref.runs.length} testes`);
    const failed = start.runs.filter(r => !r.passed);
    if (start.error) bad.push('o código inicial não carrega');
    else if (failed.length < start.runs.length - 1) bad.push('o código inicial passa em testes demais');
    for (const r of failed) {
      const step = r.steps.find(s => !s.ok);
      if (r.timeout || !step || step.kind !== 'expect') bad.push(`código inicial: "${r.name}" não falha numa conferência`);
    }
    for (const b of bad) console.log('  ERRO: ' + b);
    problems += bad.length;
  }
}
if (problems) {
  console.log(`\n${problems} problema(s)`);
  process.exit(1);
}
