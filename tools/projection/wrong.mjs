// Aplica cada resposta errada de Tests/ProjectionCoreTests/WrongAnswers.json à solução do
// checkpoint e confere que pelo menos um teste falha, em inglês e em português. Uma resposta
// errada que passa em tudo quer dizer que falta teste.
//
//   node tools/projection/wrong.mjs          todas
//   node tools/projection/wrong.mjs -v       com o teste que pegou cada uma
//   node tools/projection/wrong.mjs iso      só as de um checkpoint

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
  console.log('ERRO: ' + message);
  problems++;
};

for (const id of byId.keys()) {
  const count = wrongs.filter(wrong => wrong.checkpoint === id).length;
  if (count < 3) fail(`${id} tem ${count} respostas erradas, precisa de 3`);
}
for (const wrong of wrongs) {
  if (only && wrong.checkpoint !== only) continue;
  const checkpoint = byId.get(wrong.checkpoint);
  if (!checkpoint) {
    fail(`o checkpoint ${wrong.checkpoint} não existe`);
    continue;
  }
  for (const lang of ['en', 'pt']) {
    const code = solution(checkpoint.meta.number, lang);
    if (code.split(wrong.find).length !== 2) {
      fail(`${wrong.checkpoint} [${lang}]: "${wrong.find}" precisa aparecer uma vez só na solução`);
      continue;
    }
    const result = suite(checkpoint.dir(lang), lang, checkpoint.meta, code.replace(wrong.find, () => wrong.replace));
    const caught = result.error ? 'não carrega' : result.runs.find(run => !run.passed)?.name;
    if (!caught) fail(`${wrong.checkpoint} [${lang}]: "${wrong.mistake}" passa em tudo`);
    else if (verbose && lang === 'pt') console.log(`ok ${wrong.checkpoint}: ${wrong.mistake} → ${caught}`);
  }
}
console.log(problems ? `\n${problems} problema(s)` : `${wrongs.length} respostas erradas, todas pegas`);
if (problems) process.exit(1);
