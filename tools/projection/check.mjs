// Runs the projection checkpoint tests in Node, without the app, against the solution (its snippet
// in pieces.ts) and against the starting code, in both languages. The solution has to pass
// everything, with at least 6 tests; the starting code has to fail almost everything, always at an
// assertion.
//
//   node tools/projection/check.mjs              all checkpoints
//   node tools/projection/check.mjs iso          only those (the id or the part)
//   node tools/projection/check.mjs iso -v       with the steps of each test
//   node tools/projection/check.mjs iso --file x.ts   any file in place of the learner's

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
  console.log(`  ${label}: ${result.runs.filter(run => run.passed).length} of ${result.runs.length}`);
  for (const run of result.runs) {
    const failed = run.steps.find(step => !step.ok);
    let why = '';
    if (run.timeout) why = `  (prazo: ${run.timeout})`;
    else if (failed) why = `  ${failed.label}` + (failed.error ? ` → ${failed.error}` : ` → ${failed.actual}, expected ${failed.expected}`);
    if (verbose || (!run.passed && label !== 'starting code')) console.log(`    ${run.passed ? '✓' : '✗'} ${run.name}${run.passed ? '' : why}`);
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
    report('solution', reference);
    const starter = suite(dir(lang), lang, meta, readFileSync(join(dir(lang), 'starter.ts'), 'utf8'));
    report('starting code', starter);

    const bad = [];
    if (reference.error || reference.runs.some(run => !run.passed)) bad.push('the solution fails');
    if (reference.runs.length < 6) bad.push(`only ${reference.runs.length} tests`);
    const failed = starter.runs.filter(run => !run.passed);
    if (starter.error) bad.push('the starting code does not load');
    else if (failed.length < starter.runs.length - 1) bad.push('the starting code passes too many tests');
    for (const run of failed) {
      const step = run.steps.find(s => !s.ok);
      if (run.timeout || !step || step.kind !== 'expect') bad.push(`starting code: "${run.name}" does not fail on a check`);
    }
    for (const problem of bad) console.log(`  ERROR: ${problem}`);
    problems += bad.length;
  }
}
console.log(problems ? `\n${problems} problem(s)` : '\nall good');
if (problems) process.exit(1);
