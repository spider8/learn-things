// Aplica cada resposta errada de Tests/BrowserCoreTests/WrongAnswers.json à solução do checkpoint
// e confere que pelo menos um teste falha, em inglês e em português. Uma resposta errada que passa
// em tudo quer dizer que falta teste.
//
//   node tools/browser/wrong.mjs          todas
//   node tools/browser/wrong.mjs -v       com o teste que pegou cada uma
//   node tools/browser/wrong.mjs tokenizer só as de um checkpoint

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkpoints, solution, suite } from './suite.mjs';

const repo = join(dirname(fileURLToPath(import.meta.url)), '../..');
const wrongs = JSON.parse(readFileSync(join(repo, 'Tests/BrowserCoreTests/WrongAnswers.json'), 'utf8'));
const args = process.argv.slice(2);
const verbose = args.includes('-v');
const only = args.find(a => !a.startsWith('-'));

const byId = new Map(checkpoints().map(c => [c.id, c]));
let problems = 0;
for (const id of byId.keys()) {
  const count = wrongs.filter(w => w.checkpoint === id).length;
  if (count < 3) {
    console.log(`ERRO: ${id} tem ${count} respostas erradas, precisa de 3`);
    problems++;
  }
}
for (const wrong of wrongs) {
  if (only && wrong.checkpoint !== only) continue;
  const c = byId.get(wrong.checkpoint);
  if (!c) {
    console.log(`ERRO: o checkpoint ${wrong.checkpoint} não existe`);
    problems++;
    continue;
  }
  for (const lang of ['en', 'pt']) {
    const code = solution(c.meta.number, lang);
    if (code.split(wrong.find).length !== 2) {
      console.log(`ERRO: ${wrong.checkpoint} [${lang}]: "${wrong.find}" precisa aparecer uma vez só na solução`);
      problems++;
      continue;
    }
    const result = suite(c.dir(lang), lang, c.meta, code.replace(wrong.find, () => wrong.replace));
    const caught = result.error ? 'não carrega' : result.runs.find(r => !r.passed)?.name;
    if (!caught) {
      console.log(`ERRO: ${wrong.checkpoint} [${lang}]: "${wrong.mistake}" passa em tudo`);
      problems++;
    } else if (verbose && lang === 'en') {
      console.log(`ok ${wrong.checkpoint}: ${wrong.mistake} → ${caught}`);
    }
  }
}
console.log(problems ? `\n${problems} problema(s)` : `${wrongs.length} respostas erradas, todas pegas`);
if (problems) process.exit(1);
