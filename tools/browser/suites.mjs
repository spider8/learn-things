// Filtra as suítes oficiais pelo subconjunto do curso e confere a referência contra elas:
// os testes de tokenizador do html5lib, os de árvore (hoje no WPT) e os de URL do WPT.
//
//   node tools/browser/suites.mjs <html5lib-tests> <wpt>            confere e mostra o que falha
//   node tools/browser/suites.mjs <html5lib-tests> <wpt> --write    grava html5lib.ts e urlcases.ts
//
// Os dois repositórios ficam fora do projeto; só os casos filtrados entram nele.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';
import vm from 'node:vm';
import { engine, read, root, strip } from './engine.mjs';

const [html5libDir, wptDir] = process.argv.slice(2).filter(a => !a.startsWith('--'));
if (!html5libDir || !wptDir) {
  console.error('uso: node tools/browser/suites.mjs <html5lib-tests> <wpt> [--write]');
  process.exit(2);
}
const write = process.argv.includes('--write');
const ctx = engine();
vm.runInContext(strip(read('js', 'testkit.ts')), ctx, { filename: 'testkit.ts' });
const P = ctx.__reference;
const commit = dir => execFileSync('git', ['-C', dir, 'log', '-1', '--format=%H'], { encoding: 'utf8' }).trim();

// ---------- Tokenizador ----------

// Os nomes da tabela inteira, para saber quando uma referência cai num nome que o curso não tem.
const FULL_NAMES = new Set();
for (const t of JSON.parse(readFileSync(join(html5libDir, 'tokenizer/namedEntities.test'), 'utf8')).tests) {
  if (!t.description.startsWith('Bad')) FULL_NAMES.add(t.input.slice(1).replace(/;$/, ''));
}
const COURSE_NAMES = new Set(['amp', 'lt', 'gt', 'quot', 'nbsp', 'copy', 'apos', 'mdash', 'ndash', 'hellip']);

// Por que um caso fica de fora, ou null se ele está dentro do subconjunto.
function outsideTokenizer(t, input) {
  if (t.doubleEscaped) return 'código de escape duplo';
  if (input.includes('\0')) return 'caractere NUL';
  for (const m of input.matchAll(/&([A-Za-z0-9]+)/g)) {
    for (let n = 1; n <= m[1].length; n++) {
      const name = m[1].slice(0, n);
      if (FULL_NAMES.has(name) && !COURSE_NAMES.has(name)) return 'referência fora da tabela do curso';
    }
  }
  for (const m of input.matchAll(/&#([xX][0-9a-fA-F]+|[0-9]+)/g)) {
    const code = /^[xX]/.test(m[1]) ? parseInt(m[1].slice(1), 16) : parseInt(m[1], 10);
    if (code >= 0x80 && code <= 0x9f) return 'referência numérica da tabela do Windows-1252';
  }
  // A especificação passou a ter instruções de processamento em 2026; o WebKit ainda faz delas um
  // comentário falso, e o curso segue o WebKit.
  if (input.includes('<?')) return 'instrução de processamento';
  // O JSON.parse põe as chaves numéricas na frente, e a ordem dos atributos se perde.
  if (t.output.some(o => o[0] === 'StartTag' && Object.keys(o[2]).some(k => /^\d+$/.test(k)))) return 'atributo de nome numérico';
  if (t.output.some(o => o[0] === 'DOCTYPE' && (o[2] !== null || o[3] !== null))) return 'doctype com PUBLIC ou SYSTEM';
  return null;
}

// Os casos que começam dentro de <style>, <title> ou <textarea> viram uma página que abre a tag.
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

// ---------- Árvore ----------

// As tags que a peça da árvore trata. Ficam de fora as de formatação (b, i, a, em, strong...), que
// a especificação reabre depois de um bloco e o curso não, e tudo o que tem modo próprio: tabelas,
// formulários, template, frames, SVG e MathML.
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
  if (t.flags.has('script-on')) return 'com script ligado';
  const why = outsideTokenizer({ output: [] }, input);
  if (why) return why;
  if (/^\| *<!DOCTYPE [^>]*"/m.test(t.document.join('\n'))) return 'doctype com PUBLIC ou SYSTEM';
  for (const token of P.tokenize(input)) {
    if ((token.type === 'start' || token.type === 'end') && !TREE_TAGS.has(token.name)) return 'tag fora do curso';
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
      // O curso não guarda o doctype na árvore: ele só decide o modo de quirks.
      const tree = t.document.filter(l => !/^\| <!DOCTYPE/.test(l)).join('\n');
      cases.push([input, tree]);
    }
  }
  return { cases, skipped };
}

// ---------- URL ----------

// A peça de URL só conhece http e https, sem usuário nem senha, e hosts de letras, dígitos, ponto e
// hífen. Ficam de fora hosts que o parser de IPv4 reescreve (0x7f.1), IPv6, nomes internacionais e
// os outros esquemas, cada um com regras próprias.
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
    if (scheme && !/^https?$/i.test(scheme[1])) return 'esquema que não é http nem https';
    const authority = authorityOf(text);
    if (authority === null) continue;
    if (authority.includes('@')) return 'usuário e senha';
    if (!/^[A-Za-z0-9.-]*(:\d*)?$/.test(authority)) return 'host fora do curso';
    const host = authority.replace(/:\d*$/, '');
    if (/(^|\.)(0x[0-9a-f]*|\d+)\.?$/i.test(host)) return 'host de IPv4';
  }
  if (c.base === null && !SCHEME.test(c.input.replace(/^[\u0000-\u0020]+/, ''))) return 'relativa sem base';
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

// ---------- Relatório ----------

// Uma linha por caso, para o diff do arquivo gravado mostrar o que mudou.
// Os de ASCII que se lê primeiro, e do menor para o maior: o primeiro caso que falha é o mais
// fácil de ler.
const odd = input => (/[^\t\n\f\r\x20-\x7e]/.test(input) ? 1 : 0);
const rows = cases => cases
  .slice()
  .sort((a, b) => odd(a[0]) - odd(b[0]) || a[0].length - b[0].length || (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0))
  .map(c => JSON.stringify(c))
  .join(',\n');

// O mesmo caso aparece em mais de um arquivo, ou em mais de um estado inicial: fica um só.
const unique = ({ cases, skipped }) => ({ cases: [...new Map(cases.map(c => [JSON.stringify(c), c])).values()], skipped });
const suites = [
  ['tokenizador', unique(tokenizerCases()), 'tokenSuiteDifferences'],
  ['árvore', unique(treeCases()), 'treeSuiteDifferences'],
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
    console.error('\na referência difere de alguma suíte: nada gravado');
    process.exit(1);
  }
  const license = (dir, file) => readFileSync(join(dir, file), 'utf8').trim().replace(/\*\//g, '* /');
  const [tokens, trees, urls] = suites.map(s => s[1].cases);
  writeFileSync(join(root, 'js/html5lib.ts'), `/* Gerado por tools/browser/suites.mjs: não edite à mão.

   Os casos das suítes que os navegadores usam para conferir o parser de HTML, reduzidos ao que o
   curso cobre.

   HTML5LIB_TOKENS: [entrada, tokens como os testes os mostram], dos testes de tokenizador do
   html5lib (github.com/html5lib/html5lib-tests, commit ${commit(html5libDir)}).

   HTML5LIB_TREES: [entrada, árvore], dos testes de árvore no formato do html5lib, que hoje vivem no
   WPT (github.com/web-platform-tests/wpt, html/syntax/parsing, commit ${commit(wptDir)}).
   A árvore vem sem o doctype, que o curso não guarda.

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
  writeFileSync(join(root, 'js/urlcases.ts'), `/* Gerado por tools/browser/suites.mjs: não edite à mão.

   Os casos de URL do WPT (github.com/web-platform-tests/wpt, url/resources/urltestdata.json,
   commit ${commit(wptDir)}), reduzidos ao que o curso cobre: [entrada, base,
   resultado], com null no resultado quando a URL não é válida.

${license(wptDir, 'LICENSE.md')} */

var URL_CASES: [string, string | null, string | null][] = [
${rows(urls)},
];
`);
  console.log('\ngravados js/html5lib.ts e js/urlcases.ts');
}
