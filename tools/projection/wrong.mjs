// Applies each wrong answer in Tests/ProjectionCoreTests/WrongAnswers.json to the checkpoint's
// solution and checks that at least one test fails, in English and in Portuguese. A wrong answer
// that passes everything means a test is missing.
//
//   node tools/projection/wrong.mjs          all of them
//   node tools/projection/wrong.mjs -v       with the test that caught each one
//   node tools/projection/wrong.mjs iso      only those of one checkpoint

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { checkpoints, repo, solution, suite } from './suite.mjs';

const wrongs = JSON.parse(readFileSync(join(repo, 'Tests/ProjectionCoreTests/WrongAnswers.json'), 'utf8'));
const args = process.argv.slice(2);
const verbose = args.includes('-v');
const only = args.find(arg => !arg.startsWith('-'));

const byId = new Map(checkpoints().map(checkpoint => [checkpoint.id, checkpoint]));
let problems = 0;
const fail = message => {
  console.log('ERROR: ' + message);
  problems++;
};

for (const id of byId.keys()) {
  const count = wrongs.filter(wrong => wrong.checkpoint === id).length;
  if (count < 3) fail(`${id} has ${count} wrong answers, needs 3`);
}
for (const wrong of wrongs) {
  if (only && wrong.checkpoint !== only) continue;
  const checkpoint = byId.get(wrong.checkpoint);
  if (!checkpoint) {
    fail(`checkpoint ${wrong.checkpoint} does not exist`);
    continue;
  }
  for (const lang of ['en', 'pt']) {
    const code = solution(checkpoint.meta.number, lang);
    if (code.split(wrong.find).length !== 2) {
      fail(`${wrong.checkpoint} [${lang}]: "${wrong.find}" has to appear exactly once in the solution`);
      continue;
    }
    const result = suite(checkpoint.dir(lang), lang, checkpoint.meta, code.replace(wrong.find, () => wrong.replace));
    const caught = result.error ? 'does not load' : result.runs.find(run => !run.passed)?.name;
    if (!caught) fail(`${wrong.checkpoint} [${lang}]: "${wrong.mistake}" passes everything`);
    else if (verbose && lang === 'pt') console.log(`ok ${wrong.checkpoint}: ${wrong.mistake} → ${caught}`);
  }
}
console.log(problems ? `\n${problems} problema(s)` : `${wrongs.length} wrong answers, all caught`);
if (problems) process.exit(1);
