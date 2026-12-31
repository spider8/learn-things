// The course content is written in tools/editor/content/<parte>/, and this script writes what the
// app reads to Resources/editor/<idioma>/<parte>/.
//
// Each checkpoint, in <id>/:
//   meta.json                  { number, chapter, pieces, view? }, the same in both languages
//   en.md, pt.md               the text (format in parseCheckpoint, below)
//   starter.ts, tests.ts       written once for both languages:
//     T('english', 'português')  becomes the language's string (single quotes or backticks);
//     // en: ... and // pt: ...  stay only in their language, without the prefix.
//
// Each reading, in readings/<n>-<id>.<idioma>.md: "# Title", "summary: ...", and the text.
//
//   node tools/editor/split.mjs          writes everything
//   node tools/editor/split.mjs --check  only checks that the written files are up to date

import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const content = join(here, 'content');
const resources = join(here, '../../Resources/editor');
const check = process.argv.includes('--check');

const STRING = String.raw`('(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"|\x60(?:[^\x60\\]|\\.)*\x60)`;
const CALL = new RegExp(String.raw`\bT\(\s*${STRING},\s*${STRING}\s*\)`, 'g');

export function localize(source, lang) {
  const text = source.replace(CALL, (_, en, pt) => (lang === 'en' ? en : pt));
  if (/\bT\(/.test(text)) throw new Error('T( the script did not understand: ' + text.slice(text.search(/\bT\(/)).slice(0, 80));
  const other = lang === 'en' ? 'pt' : 'en';
  return text
    .split('\n')
    .filter(line => !line.trimStart().startsWith(`// ${other}:`))
    .map(line => line.replace(new RegExp(`// ${lang}: ?`), '// '))
    .join('\n');
}

/* en.md and pt.md:

       # Title
       concept: the concept, one line
       role: the role in the map of the pieces

       The statement, in paragraphs.

       ## Hints
       - one hint per item, on one line

       ## Reading: title of the reading in the panel
       The text.

       ## Rules
       - one rule per item
*/
function parseCheckpoint(markdown, meta, file) {
  const lines = markdown.replace(/\s+$/, '').split('\n');
  const title = lines.shift().replace(/^# /, '');
  const field = name => {
    const i = lines.findIndex(l => l.startsWith(name + ': '));
    if (i < 0) throw new Error(`${file}: missing ${name}:`);
    return lines.splice(i, 1)[0].slice(name.length + 2);
  };
  const concept = field('concept');
  const role = field('role');
  const body = lines.join('\n');
  const at = heading => {
    const i = body.search(new RegExp('^## ' + heading, 'm'));
    if (i < 0) throw new Error(`${file}: missing ## ${heading}`);
    return i;
  };
  const hintsAt = at('Hints'), readingAt = at('Reading: '), rulesAt = at('Rules');
  const items = text => text.split('\n').filter(l => l.startsWith('- ')).map(l => l.slice(2).trim());
  const readingBlock = body.slice(readingAt, rulesAt);
  const readingTitle = readingBlock.split('\n')[0].replace('## Reading: ', '');
  const out = {
    number: meta.number,
    title,
    concept,
    role,
    chapter: meta.chapter,
    pieces: meta.pieces,
  };
  if (meta.view) out.view = meta.view;
  out.summary = body.slice(0, hintsAt).trim();
  out.hints = items(body.slice(hintsAt, readingAt));
  out.reading = {
    title: readingTitle,
    text: readingBlock.split('\n').slice(1).join('\n').trim(),
    rules: items(body.slice(rulesAt)),
  };
  return JSON.stringify(out, null, 2) + '\n';
}

function parseReading(markdown, file) {
  const lines = markdown.replace(/\s+$/, '').split('\n');
  const title = lines.shift().replace(/^# /, '');
  if (!lines[0].startsWith('summary: ')) throw new Error(`${file}: missing summary:`);
  const summary = lines.shift().slice(9);
  return { title, summary, text: lines.join('\n').trim() + '\n' };
}

let stale = 0;
function put(target, out) {
  const old = existsSync(target) ? readFileSync(target, 'utf8') : null;
  if (old === out) return;
  stale++;
  if (check) {
    console.log('desatualizado: ' + target);
  } else {
    mkdirSync(dirname(target), { recursive: true });
    writeFileSync(target, out);
  }
}

for (const part of readdirSync(content)) {
  const readings = join(content, part, 'readings');
  if (existsSync(readings)) {
    for (const lang of ['en', 'pt']) {
      const files = readdirSync(readings).filter(f => f.endsWith(`.${lang}.md`)).sort((a, b) => parseInt(a) - parseInt(b));
      const index = [];
      for (const f of files) {
        const id = f.replace(/^\d+-/, '').replace(`.${lang}.md`, '');
        const r = parseReading(readFileSync(join(readings, f), 'utf8'), f);
        index.push({ id, title: r.title, summary: r.summary });
        put(join(resources, lang, part, 'readings', id + '.md'), r.text);
      }
      put(join(resources, lang, part, 'readings', 'index.json'), JSON.stringify(index, null, 2) + '\n');
    }
  }
  for (const id of readdirSync(join(content, part))) {
    if (id === 'readings') continue;
    const metaFile = join(content, part, id, 'meta.json');
    if (existsSync(metaFile)) {
      const meta = JSON.parse(readFileSync(metaFile, 'utf8'));
      for (const lang of ['en', 'pt']) {
        const md = join(content, part, id, lang + '.md');
        if (!existsSync(md)) continue;
        put(join(resources, lang, part, 'checkpoints', id, 'checkpoint.json'), parseCheckpoint(readFileSync(md, 'utf8'), meta, md));
      }
    }
    for (const file of ['starter.ts', 'tests.ts']) {
      const source = join(content, part, id, file);
      if (!existsSync(source)) continue;
      for (const lang of ['en', 'pt']) {
        put(join(resources, lang, part, 'checkpoints', id, file), localize(readFileSync(source, 'utf8'), lang));
      }
    }
  }
}
if (check && stale) process.exit(1);
if (!check) console.log(stale ? `${stale} files written` : 'all up to date');
