// Roda os testes dos checkpoints de projeção no Node, sem o app, contra a solução (o trecho dela
// em pieces.ts) e contra o código inicial, nos dois idiomas. A solução precisa passar em tudo, com
// pelo menos 6 testes; o código inicial, falhar em quase tudo, sempre numa conferência.
//
//   node tools/projection/check.mjs              todos os checkpoints
//   node tools/projection/check.mjs iso          só esses (o id ou a parte)
//   node tools/projection/check.mjs iso -v       com os passos de cada teste
//   node tools/projection/check.mjs iso --file x.ts   um arquivo qualquer no lugar do aluno

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { checkpoints, solution, suite } from './suite.mjs';

const args = process.argv.slice(2);
const verbose = args.includes('-v');
const fileAt = args.indexOf('--file');
const custom = fileAt >= 0 ? readFileSync(args[fileAt + 1], 'utf8') : null;
const wanted = args.filter((arg, i) => !arg.startsWith('-') && (fileAt < 0 || i !== fileAt + 1));

function report(label, result) {
  if (result.error) return console.log(`  ${label}: ${result.error}`);
  console.log(`  ${label}: ${result.runs.filter(run => run.passed).length} de ${result.runs.length}`);
  for (const run of result.runs) {
    const failed = run.steps.find(step => !step.ok);
    let why = '';
    if (run.timeout) why = `  (prazo: ${run.timeout})`;
    else if (failed) why = `  ${failed.label}` + (failed.error ? ` → ${failed.error}` : ` → ${failed.actual}, esperado ${failed.expected}`);
    if (verbose || (!run.passed && label !== 'código inicial')) console.log(`    ${run.passed ? '✓' : '✗'} ${run.name}${run.passed ? '' : why}`);
  }
}

let problems = 0;
for (const { part, id, meta, dir } of checkpoints()) {
  if (wanted.length && !wanted.includes(id) && !wanted.includes(part)) continue;
  for (const lang of ['en', 'pt']) {
    console.log(`${part}/${id} [${lang}]`);
    if (custom) {
      report('arquivo', suite(dir(lang), lang, meta, custom));
      continue;
    }
    const reference = suite(dir(lang), lang, meta, solution(meta.number, lang));
    report('solução', reference);
    const starter = suite(dir(lang), lang, meta, readFileSync(join(dir(lang), 'starter.ts'), 'utf8'));
    report('código inicial', starter);

    const bad = [];
    if (reference.error || reference.runs.some(run => !run.passed)) bad.push('a solução falha');
    if (reference.runs.length < 6) bad.push(`só ${reference.runs.length} testes`);
    const failed = starter.runs.filter(run => !run.passed);
    if (starter.error) bad.push('o código inicial não carrega');
    else if (failed.length < starter.runs.length - 1) bad.push('o código inicial passa em testes demais');
    for (const run of failed) {
      const step = run.steps.find(s => !s.ok);
      if (run.timeout || !step || step.kind !== 'expect') bad.push(`código inicial: "${run.name}" não falha numa conferência`);
    }
    for (const problem of bad) console.log(`  ERRO: ${problem}`);
    problems += bad.length;
  }
}
console.log(problems ? `\n${problems} problema(s)` : '\ntudo certo');
if (problems) process.exit(1);
