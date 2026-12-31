// Filters the official suites by the course's subset and checks the reference against them: the
// html5lib tokenizer tests, the tree tests (now in WPT) and the WPT URL tests.
//
//   node tools/browser/suites.mjs <html5lib-tests> <wpt>            checks and shows what fails
//   node tools/browser/suites.mjs <html5lib-tests> <wpt> --write    writes html5lib.ts and urlcases.ts
//
// Both repositories stay outside the project; only the filtered cases go into it.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';
import vm from 'node:vm';
import { engine, read, root, strip } from './engine.mjs';

const [html5libDir, wptDir] = process.argv.slice(2).filter(a => !a.startsWith('--'));
if (!html5libDir || !wptDir) {
  console.error('usage: node tools/browser/suites.mjs <html5lib-tests> <wpt> [--write]');
  process.exit(2);
}
const write = process.argv.includes('--write');
const ctx = engine();
vm.runInContext(strip(read('js', 'testkit.ts')), ctx, { filename: 'testkit.ts' });
const P = ctx.__reference;
const commit = dir => execFileSync('git', ['-C', dir, 'log', '-1', '--format=%H'], { encoding: 'utf8' }).trim();

// ---------- Tokenizer ----------

// The names of the whole table, to know when a reference lands on a name the course doesn't have.
const FULL_NAMES = new Set();
for (const t of JSON.parse(readFileSync(join(html5libDir, 'tokenizer/namedEntities.test'), 'utf8')).tests) {
  if (!t.description.startsWith('Bad')) FULL_NAMES.add(t.input.slice(1).replace(/;$/, ''));
}
const COURSE_NAMES = new Set(['amp', 'lt', 'gt', 'quot', 'nbsp', 'copy', 'apos', 'mdash', 'ndash', 'hellip']);

// Why a case is left out, or null if it is within the subset.
function outsideTokenizer(t, input) {
  if (t.doubleEscaped) return 'double escape code';
  if (input.includes('\0')) return 'caractere NUL';
  for (const m of input.matchAll(/&([A-Za-z0-9]+)/g)) {
    for (let n = 1; n <= m[1].length; n++) {
      const name = m[1].slice(0, n);
      if (FULL_NAMES.has(name) && !COURSE_NAMES.has(name)) return 'reference outside the course\'s table';
    }
  }
  for (const m of input.matchAll(/&#([xX][0-9a-fA-F]+|[0-9]+)/g)) {
    const code = /^[xX]/.test(m[1]) ? parseInt(m[1].slice(1), 16) : parseInt(m[1], 10);
    if (code >= 0x80 && code <= 0x9f) return 'numeric reference from the Windows-1252 table';
  }
  // The specification gained processing instructions in 2026; WebKit still turns them into a bogus
  // comment, and the course follows WebKit.
  if (input.includes('<?')) return 'processing instruction';
  // JSON.parse puts numeric keys first, and the attribute order is lost.
  if (t.output.some(o => o[0] === 'StartTag' && Object.keys(o[2]).some(k => /^\d+$/.test(k)))) return 'attribute with a numeric name';
  if (t.output.some(o => o[0] === 'DOCTYPE' && (o[2] !== null || o[3] !== null))) return 'doctype with PUBLIC or SYSTEM';
  return null;
}

// The cases that start inside <style>, <title> or <textarea> become a page that opens the tag.
const OPENERS = { 'RAWTEXT state': ['style'], 'RCDATA state': ['title', 'textarea'] };

function ourTokens(html5libOutput) {
  const out = [];
  for (const [kind, ...rest] of html5libOutput) {
    if (kind === 'Character') {
      const last = out[out.length - 1];
      if (last && last.type === 'text') last.data += rest[0];
      else out.push({ type: 'text', data: rest[0] });
    } else if (kind === 'StartTag') {
      out.push({ type: 'start', name: rest[0], attrs: Object.entries(rest[1]).map(([name, value]) => ({ name, value })), selfClosing: rest[2] === true });
    } else if (kind === 'EndTag') {
      out.push({ type: 'end', name: rest[0] });
    } else if (kind === 'Comment') {
      out.push({ type: 'comment', data: rest[0] });
    } else if (kind === 'DOCTYPE') {
      out.push({ type: 'doctype', name: rest[0] ?? '' });
    } else {
      throw new Error(`token desconhecido ${kind}`);
    }
  }
  return out;
}

function tokenizerCases() {
  const cases = [];
  const skipped = {};
  const dir = join(html5libDir, 'tokenizer');
  for (const file of readdirSync(dir).filter(f => f.endsWith('.test')).sort()) {
    const json = JSON.parse(readFileSync(join(dir, file), 'utf8'));
    for (const t of json.tests ?? []) {
      for (const state of t.initialStates ?? ['Data state']) {
        let input = t.input;
        let expected = t.output;
        if (state !== 'Data state') {
          const opener = t.lastStartTag;
          if (!(OPENERS[state] ?? []).includes(opener)) {
            skipped[`estado inicial ${state}`] = (skipped[`estado inicial ${state}`] ?? 0) + 1;
            continue;
          }
          input = `<${opener}>` + input;
          expected = [['StartTag', opener, {}], ...expected];
        }
        const why = outsideTokenizer(t, input);
        if (why) {
          skipped[why] = (skipped[why] ?? 0) + 1;
          continue;
        }
        cases.push([input, ctx.shownTokens(ourTokens(expected))]);
      }
    }
  }
  return { cases, skipped };
}

// ---------- Tree ----------

// The tags the tree piece handles. Left out are the formatting ones (b, i, a, em, strong...), which
// the specification reopens after a block and the course doesn't, and everything with a mode of its
// own: tables, forms, template, frames, SVG and MathML.
const TREE_TAGS = new Set([
  'html', 'head', 'body', 'title', 'meta', 'link', 'base', 'style',
  'p', 'div', 'span', 'ul', 'ol', 'li', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'br', 'hr', 'img',
  'address', 'article', 'aside', 'blockquote', 'footer', 'header', 'main', 'nav', 'section', 'wbr',
]);

function datTests(text) {
  const tests = [];
  let test = null;
  let section = null;
  const lines = text.split('\n');
  lines.forEach((line, k) => {
    if (line === '#data' && (k === 0 || lines[k - 1] === '')) {
      test = { data: [], document: [], flags: new Set() };
      tests.push(test);
      section = 'data';
      return;
    }
    if (/^#[a-z-]+$/.test(line) && test) {
      section = line.slice(1);
      test.flags.add(section);
      return;
    }
    if (test && (section === 'data' || section === 'document')) test[section].push(line);
  });
  for (const t of tests) {
    while (t.document.length && t.document[t.document.length - 1] === '') t.document.pop();
  }
  return tests;
}

function outsideTree(t, input) {
  if (t.flags.has('document-fragment')) return 'fragmento';
  if (t.flags.has('script-on')) return 'with scripting on';
  const why = outsideTokenizer({ output: [] }, input);
  if (why) return why;
  if (/^\| *<!DOCTYPE [^>]*"/m.test(t.document.join('\n'))) return 'doctype with PUBLIC or SYSTEM';
  for (const token of P.tokenize(input)) {
    if ((token.type === 'start' || token.type === 'end') && !TREE_TAGS.has(token.name)) return 'tag outside the course';
  }
  return null;
}

function treeCases() {
  const cases = [];
  const skipped = {};
  const dir = join(wptDir, 'html/syntax/parsing/resources');
  for (const file of readdirSync(dir).filter(f => f.endsWith('.dat')).sort()) {
    for (const t of datTests(readFileSync(join(dir, file), 'utf8'))) {
      const input = t.data.join('\n');
      const why = outsideTree(t, input);
      if (why) {
        skipped[why] = (skipped[why] ?? 0) + 1;
        continue;
      }
      // The course doesn't keep the doctype in the tree: it only decides quirks mode.
      const tree = t.document.filter(l => !/^\| <!DOCTYPE/.test(l)).join('\n');
      cases.push([input, tree]);
    }
  }
  return { cases, skipped };
}

// ---------- URL ----------

// The URL piece only knows http and https, without user or password, and hosts made of letters,
// digits, dot and hyphen. Left out are hosts the IPv4 parser rewrites (0x7f.1), IPv6, international
// names and the other schemes, each with rules of its own.
const SCHEME = /^([A-Za-z][A-Za-z0-9+.-]*):/;

function authorityOf(input) {
  const clean = input.replace(/^[\u0000-\u0020]+|[\u0000-\u0020]+$/g, '').replace(/[\t\n\r]/g, '');
  const scheme = SCHEME.exec(clean);
  const rest = scheme ? clean.slice(scheme[0].length) : clean;
  if (!scheme && !/^[\/\\]{2}/.test(rest)) return null;
  return /^[\/\\]*([^\/\\?#]*)/.exec(rest)[1];
}

function outsideURL(c) {
  for (const text of [c.input, c.base]) {
    if (text === null) continue;
    const clean = text.replace(/^[\u0000-\u0020]+/, '');
    const scheme = SCHEME.exec(clean);
    if (scheme && !/^https?$/i.test(scheme[1])) return 'scheme that is neither http nor https';
    const authority = authorityOf(text);
    if (authority === null) continue;
    if (authority.includes('@')) return 'user and password';
    if (!/^[A-Za-z0-9.-]*(:\d*)?$/.test(authority)) return 'host outside the course';
    const host = authority.replace(/:\d*$/, '');
    if (/(^|\.)(0x[0-9a-f]*|\d+)\.?$/i.test(host)) return 'IPv4 host';
  }
  if (c.base === null && !SCHEME.test(c.input.replace(/^[\u0000-\u0020]+/, ''))) return 'relative with no base';
  return null;
}

function urlCases() {
  const cases = [];
  const skipped = {};
  const all = JSON.parse(readFileSync(join(wptDir, 'url/resources/urltestdata.json'), 'utf8'));
  for (const c of all) {
    if (typeof c === 'string') continue;
    const why = outsideURL(c);
    if (why) {
      skipped[why] = (skipped[why] ?? 0) + 1;
      continue;
    }
    cases.push([c.input, c.base, c.failure ? null : c.href]);
  }
  return { cases, skipped };
}

// ---------- Report ----------

// One line per case, so the diff of the written file shows what changed.
// The ASCII ones are read first, and from shortest to longest: the first case that fails is the
// easiest to read.
const odd = input => (/[^\t\n\f\r\x20-\x7e]/.test(input) ? 1 : 0);
const rows = cases => cases
  .slice()
  .sort((a, b) => odd(a[0]) - odd(b[0]) || a[0].length - b[0].length || (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0))
  .map(c => JSON.stringify(c))
  .join(',\n');

// The same case shows up in more than one file, or in more than one initial state: only one stays.
const unique = ({ cases, skipped }) => ({ cases: [...new Map(cases.map(c => [JSON.stringify(c), c])).values()], skipped });
const suites = [
  ['tokenizador', unique(tokenizerCases()), 'tokenSuiteDifferences'],
  ['tree', unique(treeCases()), 'treeSuiteDifferences'],
  ['URL', unique(urlCases()), 'urlSuiteDifferences'],
];
let failed = 0;
for (const [name, { cases, skipped }, check] of suites) {
  const differences = ctx[check](P, cases);
  failed += differences.length;
  console.log(`${name}: ${cases.length} casos no subconjunto, ${differences.length} diferentes`);
  console.log('  fora:', skipped);
  for (const d of differences.slice(0, Number(process.env.SHOW ?? 10))) console.log('  ' + d.replace(/\n/g, '\n  '));
}

if (write) {
  if (failed) {
    console.error('\nthe reference differs from some suite: nothing written');
    process.exit(1);
  }
  const license = (dir, file) => readFileSync(join(dir, file), 'utf8').trim().replace(/\*\//g, '* /');
  const [tokens, trees, urls] = suites.map(s => s[1].cases);
  writeFileSync(join(root, 'js/html5lib.ts'), `/* Generated by tools/browser/suites.mjs: do not edit by hand.

   The cases from the suites browsers use to check their HTML parser, cut down to what the course
   covers.

   HTML5LIB_TOKENS: [input, tokens as the tests show them], from the html5lib tokenizer tests
   (github.com/html5lib/html5lib-tests, commit ${commit(html5libDir)}).

   HTML5LIB_TREES: [input, tree], from the tree tests in the html5lib format, which now live in
   WPT (github.com/web-platform-tests/wpt, html/syntax/parsing, commit ${commit(wptDir)}).
   The tree comes without the doctype, which the course does not keep.

   html5lib-tests:

${license(html5libDir, 'LICENSE')}

   web-platform-tests:

${license(wptDir, 'LICENSE.md')} */

var HTML5LIB_TOKENS: [string, string[]][] = [
${rows(tokens)},
];

var HTML5LIB_TREES: [string, string][] = [
${rows(trees)},
];
`);
  writeFileSync(join(root, 'js/urlcases.ts'), `/* Generated by tools/browser/suites.mjs: do not edit by hand.

   The URL cases from WPT (github.com/web-platform-tests/wpt, url/resources/urltestdata.json,
   commit ${commit(wptDir)}), cut down to what the course covers: [input, base,
   result], with null as the result when the URL is not valid.

${license(wptDir, 'LICENSE.md')} */

var URL_CASES: [string, string | null, string | null][] = [
${rows(urls)},
];
`);
  console.log('\nwrote js/html5lib.ts and js/urlcases.ts');
}
