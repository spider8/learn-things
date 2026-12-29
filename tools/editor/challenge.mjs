// Confere o desafio final do Editor de bolso: cada passo, somado aos anteriores, roda no Vim deste
// Mac e na referência, e a linha perguntada tem de ser a resposta certa nos dois.

import { readFileSync } from 'node:fs';
import { chunks, engine, runCase } from './engine.mjs';
import { runVim } from './vim.mjs';

const data = JSON.parse(readFileSync(new URL('../../Resources/editor/lab/challenge.json', import.meta.url), 'utf8'));
const ctx = engine();
let wrong = 0;
for (const [lang, challenge] of Object.entries(data)) {
  const lines = challenge.text.replace(/\n$/, '').split('\n');
  let keys = '';
  for (const step of challenge.steps) {
    keys += step.keys;
    // O Vim não tem piece table: essa resposta quem confere é o teste do Swift, na referência.
    if (step.asks === 'pieces') continue;
    const c = { lines, row: 0, col: 0, keys };
    const ref = runCase(ctx, c).lines[step.row - 1];
    const [vim] = runVim([{ ...c, chunks: chunks(ctx, c) }]);
    const want = step.choices[step.answer];
    if (ref !== want || vim.lines[step.row - 1] !== want) {
      wrong++;
      console.log(`ERRO ${lang} ${step.keys}: quer ${JSON.stringify(want)}, referência ${JSON.stringify(ref)}, Vim ${JSON.stringify(vim.lines[step.row - 1])}`);
    }
  }
}
console.log(wrong ? `${wrong} passos errados` : 'desafio confere com o Vim nos dois idiomas');
process.exit(wrong ? 1 : 0);
