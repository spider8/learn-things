// What the grading of the guide exercises requires beyond the source HTML:
// tools/sql/checks/cNN.json, one file per chapter, { "<id>": { … } }.
//   cases     extra scenarios: { pt, en, setup?, verify? }. The answer and the solution run in each one,
//             after `setup`, and have to match. `pt`/`en` complete "Fizemos também um teste …, e nele ela falha.".
//             `says` swaps that message for a ready sentence: a list of { column?, pt, en }. The first one
//             whose verify `column` differed applies (without `column`, any difference), and `{coluna}`
//             in the text becomes the value the learner got. Use it when verify measures the answer: the learner
//             never saw the columns, and comparing the rows says nothing.
//   expectOn  (check error) regular expression that the error message or detail must contain
//   expectIn  (check error) list of regular expressions that the failed command must contain, in
//             any case: the message doesn't tell an INSERT from an UPDATE
//   set       replaces a grading field of the exercise (only the SETTABLE ones)
//   rejects   wrong answers the grading has to reject
//   accepts   right answers, different from the solution, that it has to accept
// `rejects` and `accepts` don't go into the app: the tests read them.
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const directory = join(dirname(fileURLToPath(import.meta.url)), 'checks');
const FIELDS = ['cases', 'expectOn', 'expectIn', 'set', 'rejects', 'accepts'];
const SETTABLE = ['ordered', 'names', 'forbid', 'expect', 'alsoResult', 'verify', 'target'];

export function loadChecks() {
  const all = new Map();
  for (const file of readdirSync(directory).filter((f) => f.endsWith('.json')).sort()) {
    for (const [id, check] of Object.entries(JSON.parse(readFileSync(join(directory, file), 'utf8')))) {
      const fail = (why) => { throw new Error(`${file}, ${id}: ${why}`); };
      if (`${id.split('-')[0]}.json` !== file) fail('is in another chapter\'s file');
      for (const k of Object.keys(check)) if (!FIELDS.includes(k)) fail(`campo desconhecido: ${k}`);
      for (const k of Object.keys(check.set ?? {})) if (!SETTABLE.includes(k)) fail(`set does not change ${k}`);
      for (const c of check.cases ?? []) {
        if (!c.pt?.trim() || !c.en?.trim()) fail('todo caso tem pt e en');
        if (/[.\s]$/.test(c.pt) || /[.\s]$/.test(c.en)) fail('the case title does not end in a period');
        if (!c.setup && !c.verify) fail('case with neither setup nor verify');
        for (const r of c.says ?? []) {
          if (!r.pt?.trim() || !r.en?.trim()) fail('todo says tem pt e en');
          const names = (t) => [...t.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort().join();
          if (names(r.pt) !== names(r.en)) fail('says cita colunas diferentes em pt e en');
          for (const name of [r.column, ...names(r.pt).split(',')].filter(Boolean)) {
            if (!c.verify?.includes(name)) fail(`says cites ${name}, which verify does not return`);
          }
        }
      }
      all.set(id, check);
    }
  }
  return all;
}
