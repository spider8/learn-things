// Checks the final challenge of the pocket Editor: each step, added to the previous ones, runs in
// this Mac's Vim and in the reference, and the line asked for has to be the right answer in both.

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
    // Vim has no piece table: that answer is checked by the Swift test, on the reference.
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
