// O conteúdo em inglês é uma fonte própria, separada da do português.
//
// Resources/sql/pt/*.json sai do tools/sql/extract.mjs (HTML de origem + adaptações + correções), menos
// o concurrency.json, os roteiros e o modo livre do laboratório de concorrência, que é escrito à mão. O texto
// em inglês fica em tools/sql/translations/en/, uma entrada por texto traduzível, com a chave do lugar
// dele na estrutura em português (capítulo, seção, índice do bloco, campo) e o hash do texto em
// português de onde veio. Resources/sql/en/*.json é montado a partir da estrutura do português com
// esses textos no lugar: ids, SQL, resultados esperados e todo campo que não é prosa são copiados,
// nunca traduzidos à mão.
//
// Quando o português muda (uma correção nova, uma extração nova), o hash do trecho alterado não
// confere e o `check` o lista como velho; um bloco que entra ou sai desloca as chaves e aparece
// como entradas faltando e órfãs. Nada é sobrescrito: o build do inglês se recusa a rodar até as
// traduções concordarem de novo com o português.
//
//   node tools/sql/i18n.mjs check                  confere todas as traduções com Resources/sql/pt
//   node tools/sql/i18n.mjs build                  confere e grava Resources/sql/en/*.json
//   node tools/sql/i18n.mjs source <unit> <out>    os textos em português de uma unidade, para traduzir
//   node tools/sql/i18n.mjs adopt <unit> <file>    confere o arquivo de um tradutor e o guarda
//   node tools/sql/i18n.mjs stale                  entradas velhas, com o texto atual em português
//
// Uma unidade é o id de um capítulo (c01…c33), `parts`, `exercises`, `labs` ou `concurrency`.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { loadChecks } from './checks.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const ptDir = join(root, 'Resources/sql/pt');
const enDir = join(root, 'Resources/sql/en');
const trDir = join(root, 'tools/sql/translations/en');

const readJSON = (p) => JSON.parse(readFileSync(p, 'utf8'));
const hash = (s) => createHash('sha1').update(s).digest('hex').slice(0, 12);

// ---------- SQL tokens ----------

// Quebra o SQL em tokens, sem comentários nem espaços. Literais, identificadores entre aspas e
// corpos entre $$ ficam inteiros: dois scripts que só diferem nos comentários (ou na diagramação
// em volta deles) dão os mesmos tokens.
export function sqlTokens(sql) {
  const out = [];
  let i = 0;
  const n = sql.length;
  while (i < n) {
    const ch = sql[i];
    if (/\s/.test(ch)) { i++; continue; }
    if (ch === '-' && sql[i + 1] === '-') {
      const start = i;
      while (i < n && sql[i] !== '\n') i++;
      out.push({ comment: true, text: sql.slice(start, i) });
      continue;
    }
    if (ch === '/' && sql[i + 1] === '*') {
      const start = i;
      let depth = 1; i += 2;
      while (i < n && depth > 0) {
        if (sql[i] === '/' && sql[i + 1] === '*') { depth++; i += 2; }
        else if (sql[i] === '*' && sql[i + 1] === '/') { depth--; i += 2; }
        else i++;
      }
      out.push({ comment: true, text: sql.slice(start, i) });
      continue;
    }
    if (ch === "'" || ((ch === 'E' || ch === 'e') && sql[i + 1] === "'")) {
      let j = ch === "'" ? i + 1 : i + 2;
      while (j < n) {
        if (sql[j] === '\\' && ch !== "'") { j += 2; continue; }
        if (sql[j] === "'") { if (sql[j + 1] === "'") { j += 2; continue; } j++; break; }
        j++;
      }
      out.push({ lit: true, text: sql.slice(i, j) });
      i = j; continue;
    }
    if (ch === '"') {
      let j = i + 1;
      while (j < n && !(sql[j] === '"' && sql[j + 1] !== '"')) j += sql[j] === '"' ? 2 : 1;
      out.push({ lit: false, text: sql.slice(i, j + 1) });
      i = j + 1; continue;
    }
    if (ch === '$') {
      const m = /^\$([A-Za-z_][A-Za-z0-9_]*)?\$/.exec(sql.slice(i));
      if (m) {
        const end = sql.indexOf(m[0], i + m[0].length);
        const stop = end < 0 ? n : end + m[0].length;
        // O corpo de uma função é código: compara os tokens, não os bytes.
        out.push({ lit: false, text: m[0] });
        out.push(...sqlTokens(sql.slice(i + m[0].length, end < 0 ? n : end)));
        out.push({ lit: false, text: m[0] });
        i = stop; continue;
      }
    }
    let j = i;
    while (j < n && !/\s/.test(sql[j]) && !(sql[j] === '-' && sql[j + 1] === '-') && !(sql[j] === '/' && sql[j + 1] === '*')
      && sql[j] !== "'" && sql[j] !== '"' && !(j > i && sql[j] === '$' && /^\$([A-Za-z_][A-Za-z0-9_]*)?\$/.test(sql.slice(j)))) j++;
    if (j === i) j++;
    out.push({ lit: false, text: sql.slice(i, j) });
    i = j;
  }
  return out;
}

const codeTokens = (sql) => sqlTokens(sql).filter((t) => !t.comment);

// Mesmo código, só os comentários mudam. Com `literals`, os literais também podem mudar (uma
// mensagem mostrada ao aluno), e nada mais. Um corpo entre $$ é um literal só para o PostgreSQL, mas
// aqui é código: dentro dele valem as mesmas regras.
function sameSQL(pt, en, literals) {
  const a = codeTokens(pt), b = codeTokens(en);
  const flat = (ts) => ts.map((t) => (!t.lit ? t.text : /^\$\w*\$/.test(t.text) ? flat(codeTokens(t.text.replace(/^\$\w*\$|\$\w*\$$/g, ''))) : '\u0001')).join('');
  if (literals) return flat(a) === flat(b) && a.filter((t) => t.lit).length === b.filter((t) => t.lit).length;
  return a.map((t) => t.text).join('') === b.map((t) => t.text).join('');
}

// ---------- unidades traduzíveis ----------

const LETTERS = /[A-Za-zÀ-ÿ]/;
const ONLY_CODE = /^\s*(<code>[^<]*<\/code>[\s,;.]*)+$/;

// Um número com ponto de milhar ("5.000", "1 – 9.999") muda de idioma mesmo sem letras: o inglês
// escreve "5,000". O primeiro dígito não é zero, para "0.005" (um decimal) passar igual.
const THOUSANDS = /(?<![\d.,])[1-9]\d{0,2}(\.\d{3})+(?![\d.])/;

// Um texto que vale traduzir: tem letras ou um número com milhar, e não é só código.
const prosey = (s) => typeof s === 'string' && (LETTERS.test(s) || THOUSANDS.test(s)) && !ONLY_CODE.test(s);
const hasComment = (s) => typeof s === 'string' && sqlTokens(s).some((t) => t.comment);
// Código estático num dialeto de SQL tem a mesma conferência do SQL executável: só os comentários mudam.
const SQL_LANG = /sql|postgres|mysql|sqlite|duckdb|clickhouse|oracle|cockroach|citus|psql/;
const isSQL = (b) => SQL_LANG.test(b.lang) && !/\.conf|\.ini|\.cfg|^(typescript|go)\b/.test(b.lang);
// A solução de um exercício que se responde em outra linguagem, como o hash join em Go: os comentários são `//`.
const otherLanguage = (s) => typeof s === 'string' && !hasComment(s) && /(^|[\s;{}(])\/\/ /m.test(s);

// Cada entrada é { key, kind, get, set }. kind: html | text | sql | code | svg. Um SQL sem comentário passa
// igual para o inglês (`optional`), mas pode ter entrada, com `literals`, quando mostra um rótulo ou uma mensagem.
// O mesmo vale para um texto que é só <code>, com `code`, quando ele traz um nome genérico ("nome", "coluna").
function svgTexts(svg) {
  const re = />([^<]+)</g;
  const out = [];
  let m;
  while ((m = re.exec(svg))) if (LETTERS.test(m[1])) out.push({ start: m.index + 1, text: m[1] });
  return out;
}

function blockUnits(b, key, out) {
  const field = (obj, name, kind, k = `${key}:${name}`) => {
    const v = obj[name];
    if (kind === 'sql' ? hasComment(v) : kind === 'code' ? prosey(v) || hasComment(v) : prosey(v)) {
      out.push({ key: k, kind, sketch: b.type === 'code' && name === 'text', get: () => obj[name], set: (s) => { obj[name] = s; } });
    } else if (typeof v === 'string' && (kind === 'sql' || (kind === 'html' && LETTERS.test(v)))) {
      out.push({ key: k, kind, optional: true, sketch: b.type === 'code' && name === 'text', get: () => obj[name], set: (s) => { obj[name] = s; } });
    }
  };
  const list = (arr, name, kind) => arr.forEach((_, i) => {
    if (LETTERS.test(arr[i]) || prosey(arr[i])) out.push({ key: `${key}:${name}/${i}`, kind, optional: !prosey(arr[i]), get: () => arr[i], set: (s) => { arr[i] = s; } });
  });
  switch (b.type) {
    case 'heading': field(b, 'text', 'text'); break;
    case 'prose': case 'quote': field(b, 'html', 'html'); break;
    case 'code':
      field(b, 'lang', 'text'); field(b, 'caption', 'text');
      field(b, 'text', isSQL(b) ? 'sql' : 'code');
      break;
    case 'table':
      list(b.head, 'head', 'html');
      b.rows.forEach((r, i) => list(r, `rows/${i}`, 'html'));
      break;
    case 'definitions':
      b.items.forEach((it, i) => { field(it, 'term', 'html', `${key}:items/${i}/term`); field(it, 'html', 'html', `${key}:items/${i}/html`); });
      break;
    case 'figure': {
      field(b, 'label', 'text'); field(b, 'caption', 'html');
      svgTexts(b.svg).forEach((t, i) => out.push({
        key: `${key}:svg/${i}`, kind: 'text',
        get: () => svgTexts(b.svg)[i].text,
        set: (s) => { const cur = svgTexts(b.svg)[i]; b.svg = b.svg.slice(0, cur.start) + s + b.svg.slice(cur.start + cur.text.length); },
      }));
      break;
    }
    case 'drawing': field(b, 'title', 'text'); field(b, 'caption', 'html'); break;
    case 'callout':
      field(b, 'label', 'text'); field(b, 'title', 'text');
      b.blocks.forEach((c, i) => blockUnits(c, `${key}/${i}`, out));
      break;
    case 'example': field(b, 'title', 'text'); field(b, 'sql', 'sql'); break;
    case 'exercise':
      field(b, 'num', 'text'); field(b, 'title', 'text'); field(b, 'task', 'html');
      list(b.hints, 'hints', 'html');
      for (const f of ['starter', 'solution']) field(b, f, otherLanguage(b[f]) ? 'code' : 'sql');
      b.explain.forEach((c, i) => blockUnits(c, `${key}/x${i}`, out));
      break;
    case 'quiz':
      field(b, 'label', 'text'); field(b, 'question', 'html'); field(b, 'why', 'html');
      b.options.forEach((o) => field(o, 'html', 'html', `${key}:options/${o.key}`));
      break;
    case 'lab': field(b, 'title', 'text'); break;
    default: throw new Error(`unknown block type ${b.type} at ${key}`);
  }
}

function guideUnits(guide) {
  const units = { parts: [] };
  guide.parts.forEach((p, i) => {
    if (prosey(p.title)) units.parts.push({ key: `part/${i}:title`, kind: 'text', get: () => p.title, set: (s) => { p.title = s; } });
  });
  for (const ch of guide.chapters) {
    const out = (units[ch.id] = []);
    out.push({ key: `${ch.id}:title`, kind: 'text', get: () => ch.title, set: (s) => { ch.title = s; } });
    if (prosey(ch.lede)) out.push({ key: `${ch.id}:lede`, kind: 'html', get: () => ch.lede, set: (s) => { ch.lede = s; } });
    for (const s of ch.sections) {
      out.push({ key: `${s.id}:title`, kind: 'text', get: () => s.title, set: (v) => { s.title = v; } });
      s.blocks.forEach((b, i) => blockUnits(b, `${s.id}/${i}`, out));
    }
  }
  return units;
}

function exerciseUnits(book) {
  const out = [];
  const field = (obj, name, kind, key) => {
    const v = obj[name];
    if (kind === 'sql' ? hasComment(v) : prosey(v)) out.push({ key, kind, get: () => obj[name], set: (s) => { obj[name] = s; } });
  };
  book.modules.forEach((_, i) => field(book.modules, i, 'text', `module/${i}`));
  for (const e of book.exercises) {
    const k = `ex/${e.id}`;
    field(e, 'title', 'text', `${k}:title`);
    field(e, 'concept', 'text', `${k}:concept`);
    field(e, 'summary', 'html', `${k}:summary`);
    e.hints.forEach((_, i) => field(e.hints, i, 'html', `${k}:hints/${i}`));
    field(e, 'starter', 'sql', `${k}:starter`);
    field(e, 'solution', 'sql', `${k}:solution`);
    e.forbid.forEach((f, i) => field(f, 'message', 'html', `${k}:forbid/${i}`));
    e.traps.forEach((t, i) => field(t, 'message', 'html', `${k}:traps/${i}`));
    e.tests.forEach((t, i) => {
      field(t, 'name', 'text', `${k}:tests/${i}/name`);
      field(t, 'detail', 'html', `${k}:tests/${i}/detail`);
      field(t, 'hasText', 'text', `${k}:tests/${i}/hasText`);
      field(t, 'notText', 'text', `${k}:tests/${i}/notText`);
    });
  }
  return out;
}

function labUnits(labs) {
  const out = [];
  for (const [id, lab] of Object.entries(labs)) {
    lab.steps.forEach((st, i) => {
      if (prosey(st.note)) out.push({ key: `lab/${id}/${i}:note`, kind: 'text', get: () => st.note, set: (s) => { st.note = s; } });
    });
    if (prosey(lab.setupError)) out.push({ key: `lab/${id}:setupError`, kind: 'text', get: () => lab.setupError, set: (s) => { lab.setupError = s; } });
  }
  return out;
}

// O SQL dos passos não tem comentários e passa igual para o inglês.
function concurrencyUnits({ scenarios, free }) {
  const out = [];
  const field = (obj, name, kind, key) => {
    if (prosey(obj[name])) out.push({ key, kind, get: () => obj[name], set: (s) => { obj[name] = s; } });
  };
  for (const sc of scenarios) {
    const k = `scenario/${sc.id}`;
    field(sc, 'title', 'text', `${k}:title`);
    field(sc, 'summary', 'text', `${k}:summary`);
    sc.steps.forEach((st, i) => field(st, 'note', 'text', `${k}/${i}:note`));
    field(sc, 'explanation', 'html', `${k}:explanation`);
    for (const level of Object.keys(sc.outcomes)) field(sc.outcomes, level, 'text', `${k}:outcomes/${level}`);
  }
  field(free, 'title', 'text', 'free:title');
  field(free, 'summary', 'text', 'free:summary');
  for (const level of Object.keys(free.outcomes)) field(free.outcomes, level, 'text', `free:outcomes/${level}`);
  field(free, 'help', 'html', 'free:help');
  return out;
}

// ---------- leitura ----------

function loadPortuguese() {
  const guide = readJSON(join(ptDir, 'guide.json'));
  const book = readJSON(join(ptDir, 'exercises.json'));
  const labs = readJSON(join(ptDir, 'labs.json'));
  const concurrency = readJSON(join(ptDir, 'concurrency.json'));
  const units = { ...guideUnits(guide), exercises: exerciseUnits(book), labs: labUnits(labs), concurrency: concurrencyUnits(concurrency) };
  return { guide, book, labs, concurrency, units };
}

// O concurrency.json é lido e editado à mão: indentado, com as listas de ids numa linha só.
// Só quebras de linha de verdade, que dentro de uma string seriam `\n`: o texto nunca muda.
const readableJSON = (value) =>
  JSON.stringify(value, null, 2).replace(/\[\n\s*(-?\d+(?:,\n\s*-?\d+)*)\n\s*\]/g, (_, ids) => `[${ids.split(/,\n\s*/).join(', ')}]`) + '\n';

const unitFile = (unit) => (/^c\d+$/.test(unit) || unit === 'parts' ? join(trDir, 'guide', `${unit}.json`) : join(trDir, `${unit}.json`));
const loadTranslation = (unit) => (existsSync(unitFile(unit)) ? readJSON(unitFile(unit)) : {});

// ---------- conferências ----------

// Português que sobrou no inglês: acentos do português e palavras que o inglês não tem.
const PT_WORDS = /\b(não|nao|são|também|então|você|vocês|está|estão|isso|essa|esse|esta|este|isto|pelo|pela|pelos|pelas|uma|umas|uns|para|com|sem|que|quando|porque|mas|cada|aqui|ainda|depois|antes|onde|já|só|mais|muito|muitos|entre|sobre|até|dos|das|nas|aos|seu|sua|seus|suas|ou|em|um|na|ao|à|é|linha|linhas|tabela|tabelas|coluna|colunas|consulta|consultas|exemplo|exercício|índice|índices)\b/u;
const PT_ACCENTS = /[ãõçáàâéêíóôú]/i;

// O texto que o leitor vê, sem código: <code>, literais de SQL e identificadores.
function visibleProse(s, kind) {
  if (kind === 'sql') return sqlTokens(s).filter((t) => t.comment).map((t) => t.text).join('\n');
  if (kind === 'code') {
    const comments = [];
    s.replace(/--([^\n]*)|\/\*([\s\S]*?)\*\/|\/\/([^\n]*)|(?:^|\s)#\s([^\n]*)|(?:^|\s);\s([^\n]*)/gm, (_, a, b, c, d, e) => { comments.push(a ?? b ?? c ?? d ?? e ?? ''); return ''; });
    return comments.join('\n').replace(/'[^'\n]*'/g, ' ').replace(/"[^"\n]*"/g, ' ');
  }
  return s.replace(/<code>[\s\S]*?<\/code>/g, ' ').replace(/<[^>]+>/g, ' ').replace(/'[^'\n]{0,60}'/g, ' ');
}

// Exceções (allowed-portuguese.json): `words`, nomes em português citados no texto da interface em inglês (dados,
// como o nome de uma categoria); `data`, literais que são dados de uma tabela, e não um rótulo para o leitor;
// `english`, frases em inglês citadas no texto em português (as mensagens de erro do próprio PostgreSQL); `names`, o que
// `checkNames` tomaria por nome inventado: objetos que um texto cria e palavras de outra língua. No conteúdo, cada
// entrada usa `allow`.
const ALLOWED = readAllowed();
function readAllowed() {
  const p = join(trDir, 'allowed-portuguese.json');
  return existsSync(p) ? readJSON(p) : { words: [], data: [], english: [], keys: {} };
}

function portugueseLeft(text, kind, key) {
  if (ALLOWED.keys[key]) return null;
  // Domínios e e-mails (modern-sql.com, ana@exemplo.com) não são prosa em português.
  let prose = visibleProse(text, kind).replace(/[\w.+-]+@[\w.-]+|\b[\w-]+(\.[\w-]+)*\.(com|org|net|io|dev|br)\b/g, ' ');
  for (const w of ALLOWED.words) prose = prose.split(w).join(' ');
  const word = PT_WORDS.exec(prose);
  if (word) return word[0];
  const accent = /\S*[ãõçáàâéêíóôú]\S*/i.exec(prose);
  return accent ? accent[0] : null;
}

// Nomes das tags e destinos dos links: a tradução pode mudar a marcação de lugar, mas não criar, tirar ou redirecionar.
const tagsOf = (html) => (html.match(/<\/?[a-z0-9]+(\s+href="[^"]*")?/gi) || []).map((t) => t.toLowerCase()).sort().join(' ');
const codesOf = (html) => (html.match(/<code>[\s\S]*?<\/code>/g) || []).sort();

// Os problemas de uma entrada, ou null.
function entryProblem(u, entry) {
  const en = entry.en;
  const allow = new Set((entry.allow ?? '').split(',').filter(Boolean));
  if (typeof en !== 'string' || !en.trim()) return 'empty';
  const pt = u.get();
  // Um esqueleto de sintaxe em bloco parado (`{ ROWS | RANGE } BETWEEN início AND fim`) não roda: `code` libera os nomes.
  if (u.kind === 'sql' && !(u.sketch && allow.has('code')) && !sameSQL(pt, en, allow.has('literals'))) return 'sql differs from the Portuguese beyond comments';
  // Com `code`, um <code> pode entrar ou sair (o nome de uma coluna que o inglês precisa citar).
  const tags = (html) => tagsOf(allow.has('code') ? html.replace(/<\/?code>/g, '') : html);
  if (u.kind === 'html' && tags(pt) !== tags(en)) return `tags differ: pt [${tags(pt)}] en [${tags(en)}]`;
  if (u.kind === 'html' && !allow.has('code') && codesOf(pt).join('\u0000') !== codesOf(en).join('\u0000')) {
    const a = codesOf(pt), b = codesOf(en);
    const missing = a.filter((c) => !b.includes(c));
    const extra = b.filter((c) => !a.includes(c));
    return `inline code differs: missing ${JSON.stringify(missing)} extra ${JSON.stringify(extra)}`;
  }
  if (u.kind === 'text' && /[<>]/.test(pt) !== /[<>]/.test(en) && !/[<>]/.test(pt)) return 'markup added to plain text';
  const leak = allow.has('portuguese') ? null : portugueseLeft(en, u.kind, u.key);
  if (leak) return `looks Portuguese: “${leak}”`;
  return null;
}

// Todos os problemas das unidades pedidas, ou de todas.
function check(pt, only) {
  const problems = [];
  const units = only ? Object.fromEntries(only.map((u) => [u, pt.units[u]])) : pt.units;
  for (const [unit, list] of Object.entries(units)) {
    if (!list) { problems.push({ unit, key: '-', problem: 'no such unit' }); continue; }
    const tr = loadTranslation(unit);
    const seen = new Set();
    for (const u of list) {
      seen.add(u.key);
      const entry = tr[u.key];
      if (!entry) { if (!u.optional) problems.push({ unit, key: u.key, problem: 'missing' }); continue; }
      if (entry.src !== hash(u.get())) { problems.push({ unit, key: u.key, problem: 'stale: the Portuguese text changed' }); continue; }
      const p = entryProblem(u, entry);
      if (p) problems.push({ unit, key: u.key, problem: p });
    }
    for (const key of Object.keys(tr)) if (!seen.has(key)) problems.push({ unit, key, problem: 'orphan: no such string in the Portuguese' });
  }
  return problems;
}

function report(problems, limit = 60) {
  const byKind = {};
  for (const p of problems) byKind[p.problem.split(':')[0]] = (byKind[p.problem.split(':')[0]] ?? 0) + 1;
  for (const p of problems.slice(0, limit)) console.error(`${p.unit}  ${p.key}  ${p.problem}`);
  if (problems.length > limit) console.error(`… and ${problems.length - limit} more`);
  console.error(`${problems.length} problems: ${Object.entries(byKind).map(([k, v]) => `${k} ${v}`).join(', ')}`);
}

// ---------- textos da interface ----------

// Cada par `t("english", "português")` do Swift: o lado inglês não pode parecer português, e o
// lado português não pode ser cópia do inglês nem parecer inglês.
// Com `\b`, o "is" de "papéis" passava por inglês: a letra com acento não conta como palavra.
const EN_WORDS = /(?<!\p{L})(the|and|with|you|your|is|are|was|of|to|from|this|that|which|when|without|should|could)(?!\p{L})/u;

function swiftPairs() {
  const files = [];
  const walk = (d) => readdirSync(d, { withFileTypes: true }).forEach((e) => {
    const p = join(d, e.name);
    if (e.isDirectory()) walk(p); else if (e.name.endsWith('.swift')) files.push(p);
  });
  walk(join(root, 'Sources/SQLCore'));
  walk(join(root, 'Sources/SQLUI'));
  const str = String.raw`"""[\s\S]*?"""|"(?:[^"\\\n]|\\.)*"`;
  const re = new RegExp(String.raw`\bt\(\s*(${str})\s*,\s*(${str})\s*\)`, 'g');
  const unquote = (q) => (q.startsWith('"""') ? q.slice(3, -3) : q.slice(1, -1)).replace(/\\\(([^()]|\([^()]*\))*\)/g, ' ');
  const out = [];
  for (const f of files) {
    const src = readFileSync(f, 'utf8');
    for (const m of src.matchAll(re)) {
      const line = src.slice(0, m.index).split('\n').length;
      out.push({ where: `${f.slice(root.length + 1)}:${line}`, en: unquote(m[1]), pt: unquote(m[2]) });
    }
  }
  return out;
}

// ---------- português que passa por código ----------

// Um rótulo num SELECT, a mensagem de um RAISE, o comentário de um trecho em Go e a saída gravada de um laboratório
// passam pelo `check` das traduções como código. Quem diz o que é português aqui é o próprio conteúdo: as palavras
// que o texto em português usa, comentários incluídos, e o inglês nunca usa. Os nomes de tabelas e colunas ficam em português nos dois.
const wordsOf = (s) => s.toLowerCase().match(/\p{L}+/gu) ?? [];
// `criado_em`, `c33.conta`, `$.marca`, `ana@x.com`, `/contato`, `produto-por-id`, `lento(`: nomes, não palavras.
const withoutNames = (s) => s.replace(/^[a-z]+(-[a-z]+)+:?$|[\p{L}\w]+(?=\()/gu, ' ').replace(/\bTODO\b/g, ' ').replace(/[\p{L}\w]*[_$@./{}%:\d][\p{L}\w.@_$/{}:%-]*\p{L}[\p{L}\w]*/gu, ' ');

function onlyPortuguese(units) {
  const pt = new Set(), en = new Set(['etc']);
  const words = (s, kind) => wordsOf(visibleProse(s, kind === 'text' ? 'html' : kind).replace(/[“"][^”"\n]{0,80}[”"]/g, ' '));
  for (const [unit, list] of Object.entries(units)) {
    const tr = loadTranslation(unit);
    for (const u of list) {
      words(u.get(), u.kind).forEach((w) => pt.add(w));
      if (tr[u.key]) words(tr[u.key].en, u.kind).forEach((w) => en.add(w));
    }
  }
  return new Set([...pt].filter((w) => w.length > 1 && !en.has(w)));
}

const SQL_VERB = /\b(SELECT|INSERT|UPDATE|DELETE|CREATE|ALTER|DROP|CALL|MERGE)\b/;

// Os comentários de qualquer linguagem e os textos entre aspas de um trecho, com o que é nome de coisa à parte.
function snippetTexts(source, sql) {
  if (sql) {
    const tokens = sqlTokens(source);
    return {
      comments: tokens.filter((t) => t.comment).map((t) => t.text),
      strings: tokens.filter((t) => t.lit).map((t) => t.text.replace(/^[Ee]?'|'$/g, '')),
      names: tokens.filter((t) => !t.comment && !t.lit).map((t) => t.text).join(' '),
    };
  }
  const comments = [], strings = [];
  const names = source
    .replace(/`((?:[^`\\]|\\.)*)`|"((?:[^"\\\n]|\\.)*)"|'((?:[^'\\\n]|\\.)*)'|--([^\n]*)|\/\*([\s\S]*?)\*\/|(?<!:)\/\/([^\n]*)|(?<=^|\s)#\s([^\n]*)/gm, (_, a, b, c, ...rest) => {
      const string = a ?? b ?? c;
      if (string === undefined) comments.push(rest.slice(0, 4).find((x) => x !== undefined) ?? '');
      else strings.push(string.replace(/\$\{[^}]*\}/g, ' '));
      return ' ';
    });
  return { comments, strings, names };
}

// O inglês montado, bloco a bloco: `en` é o guia, os exercícios, os laboratórios e a concorrência de Resources/sql/en.
function checkSnippets(pt) {
  const problems = [];
  const foreign = onlyPortuguese(pt.units);
  const seed = readFileSync(join(root, 'Resources/sql/database.json'), 'utf8');
  const data = new Set(ALLOWED.data);
  const read = (name) => readJSON(join(enDir, `${name}.json`));
  const find = (text, known) => wordsOf(withoutNames(text)).find((w) => foreign.has(w) && !known?.has(w));
  const say = (unit, key, word, text) => problems.push({ unit, key, problem: `looks Portuguese: “${word}” in ${JSON.stringify(text.trim().slice(0, 80))}` });
  const isData = (text) => data.has(text) || seed.includes(text) || /^\s*[[{]/.test(text);

  // `cited`: o que o enunciado pede letra por letra, e a correção compara.
  const snippet = (unit, key, source, sql, known, cited = '') => {
    if (typeof source !== 'string') return;
    const { comments, strings, names } = snippetTexts(source, sql);
    const own = new Set(names.match(/[\p{L}\w]+/gu));
    for (const c of comments) { const w = find(c.replace(/'[^'\n]*'|"[^"\n]*"/g, ' '), known); if (w) say(unit, key, w, c); }
    for (const s of strings) {
      if (isData(s) || cited.includes(s)) continue;
      // `'medida'::regclass` e `LIKE 'filhos%'`: o nome de uma tabela do próprio trecho.
      if (own.has(s.replace(/%$/, ''))) continue;
      const w = find(s, SQL_VERB.test(s) ? known : undefined);
      if (w) say(unit, key, w, s);
    }
  };
  const allowed = (unit, key) => (loadTranslation(unit)[key]?.allow ?? '').split(',').includes('portuguese');

  for (const ch of read('guide').chapters) {
    const blocks = [];
    const collect = (list, key) => list.forEach((b, i) => {
      blocks.push([b, `${key}/${i}`]);
      if (b.type === 'callout') collect(b.blocks, `${key}/${i}`);
      if (b.type === 'exercise') collect(b.explain, `${key}/${i}/x`);
    });
    for (const s of ch.sections) collect(s.blocks, s.id);
    const known = new Set(wordsOf(seed.replace(/'(?:[^']|'')*'/g, ' ')));
    for (const [b] of blocks) {
      for (const f of ['sql', 'starter', 'solution']) if (b[f]) wordsOf(snippetTexts(b[f], !otherLanguage(b[f])).names).forEach((w) => known.add(w));
      if (b.type === 'code') wordsOf(snippetTexts(b.text, isSQL(b)).names).forEach((w) => known.add(w));
    }
    for (const [b, key] of blocks) {
      if (b.type === 'example' && !allowed(ch.id, `${key}:sql`)) snippet(ch.id, `${key}:sql`, b.sql, true, known);
      if (b.type === 'code' && !allowed(ch.id, `${key}:text`)) snippet(ch.id, `${key}:text`, b.text, isSQL(b), known);
      if (b.type !== 'exercise') continue;
      const cited = [b.task, ...b.hints].join('\n').replace(/<[^>]+>/g, '').replace(/&gt;/g, '>').replace(/&lt;/g, '<').replace(/&amp;/g, '&');
      for (const f of ['starter', 'solution']) if (!allowed(ch.id, `${key}:${f}`)) snippet(ch.id, `${key}:${f}`, b[f], !otherLanguage(b[f]), known, `${cited}\n${f === 'solution' ? b.starter : ''}`);
      b.cases.forEach((c, i) => [c.title, ...c.says.map((r) => r.text)].forEach((text) => {
        const w = find(visibleProse(text ?? '', 'html'), known);
        if (w) say(ch.id, `${key}:cases/${i}`, w, text);
      }));
    }
  }
  for (const e of read('exercises').exercises) {
    const cited = [e.summary, ...e.hints].join('\n').replace(/<[^>]+>/g, '');
    const known = new Set([seed, snippetTexts(e.starter, true).names, snippetTexts(e.solution, true).names].flatMap(wordsOf));
    for (const f of ['starter', 'solution']) snippet('exercises', `ex/${e.id}:${f}`, e[f], true, known, cited);
  }
  // Uma saída gravada: os nomes das colunas ficam, e o resto é dado ou mensagem do servidor.
  for (const [id, lab] of Object.entries(read('labs'))) {
    const known = new Set(lab.steps.flatMap((st) => wordsOf(snippetTexts(st.sql ?? '', true).names)));
    lab.steps.forEach((st, i) => {
      const key = `lab/${id}/${i}`;
      snippet('labs', `${key}:sql`, st.sql, true, known);
      const cells = [st, st.observe].flatMap((r) => (r?.rows ?? []).flat());
      const lines = [st.error, st.observe?.error].flatMap((e) => (e ? Object.values(e) : []));
      for (const text of [...cells, ...lines]) {
        if (typeof text !== 'string' || isData(text)) continue;
        const w = find(text, known);
        if (w) say('labs', key, w, text);
      }
    });
  }
  return problems;
}

// ---------- nomes inventados no meio da frase ----------

// `GROUP BY nome_do_alias`, `pg_input_is_valid(texto, tipo)`: um nome que só existe na frase é um lugar a preencher, e
// quem lê em inglês precisa entendê-lo. Os nomes do banco `loja` e os dos esquemas do capítulo ficam em português.
const identifiers = (s) => s.toLowerCase().match(/[\p{L}\w]+/gu) ?? [];
const unaccented = (w) => w.normalize('NFD').replace(/\p{M}/gu, '');
const inlineCode = (html) => [...html.matchAll(/<code>([\s\S]*?)<\/code>/g)].map((m) => m[1].replace(/&\w+;/g, ' '));

// As palavras que a prosa em português usa e a em inglês quase nunca, com e sem acento: é assim que elas entram num nome.
function mostlyPortuguese(units) {
  const count = { pt: new Map(), en: new Map() };
  const add = (side, s, kind) => wordsOf(visibleProse(s, kind === 'text' ? 'html' : kind)).forEach((w) => count[side].set(w, (count[side].get(w) ?? 0) + 1));
  for (const [unit, list] of Object.entries(units)) {
    const tr = loadTranslation(unit);
    for (const u of list) {
      add('pt', u.get(), u.kind);
      if (tr[u.key]) add('en', tr[u.key].en, u.kind);
    }
  }
  const words = [...count.pt].filter(([w, n]) => w.length > 1 && n >= 8 * (count.en.get(w) ?? 0)).map(([w]) => w);
  return new Set([...words, ...words.map(unaccented).filter((w) => !count.en.has(w))]);
}

function checkNames(pt, pairs) {
  const problems = [];
  const foreign = mostlyPortuguese(pt.units);
  const database = readJSON(join(root, 'Resources/sql/database.json'));
  const shared = [database.seed, database.bootstrap, ...(ALLOWED.names ?? [])].flatMap(identifiers);
  // As palavras de um nome que não vêm do banco: em `staging_produtos` só sobra `staging`, `autor7` é um valor de `autor`, e em
  // `nome_do_alias` sobra o `do`, que sozinho nunca é nome. Em `comTransacao`, cada maiúscula abre uma palavra.
  const invented = (code, known) => (code.match(/[\p{L}\w]+/gu) ?? []).filter((name) => {
    const parts = name.split(/[_\d]+|(?<=\p{Ll})(?=\p{Lu})/u).map((part) => part.toLowerCase());
    const own = parts.map((part) => !/^d[aeo]s?$/.test(part) && known.has(part));
    parts.forEach((_, i) => {
      for (let j = i + 2; j <= parts.length; j++) if (known.has(parts.slice(i, j).join('_'))) own.fill(true, i, j);
    });
    return !known.has(name.toLowerCase()) && parts.some((part, i) => !own[i] && (foreign.has(part) || /^d[aeo]s?$/.test(part)));
  });
  const say = (unit, key, names, code) => { if (names.length) problems.push({ unit, key, problem: `made-up Portuguese name: “${[...new Set(names)].join('”, “')}” in ${JSON.stringify(code.trim().slice(0, 90))}` }); };

  const everything = new Set(shared);
  const chapters = new Map(pt.guide.chapters.map((ch) => {
    const sources = [database.setups[ch.id] ?? ''];
    const collect = (b) => {
      sources.push(...['sql', 'starter', 'solution', 'verify'].map((f) => b[f] ?? ''), ...(b.cases ?? []).flatMap((c) => [c.setup ?? '', c.verify ?? '']));
      [...(b.blocks ?? []), ...(b.explain ?? [])].forEach(collect);
    };
    ch.sections.forEach((s) => s.blocks.forEach(collect));
    const known = new Set([...shared, ...sources.flatMap(identifiers)]);
    known.forEach((w) => everything.add(w));
    return [ch.id, known];
  }));
  pt.book.exercises.forEach((e) => [e.starter, e.solution].flatMap(identifiers).forEach((w) => everything.add(w)));

  for (const [unit, list] of Object.entries(pt.units)) {
    const known = chapters.get(unit) ?? everything;
    const tr = loadTranslation(unit);
    for (const u of list) {
      const entry = tr[u.key];
      const text = entry?.en ?? u.get();
      let codes;
      if (u.kind === 'html' || u.kind === 'text') codes = inlineCode(text);
      else {
        // De um script que roda só os comentários são do texto, e neles o que tem `_` é nome.
        const { names, comments } = snippetTexts(text, u.kind === 'sql');
        codes = [...(u.sketch ? [names] : []), ...comments.map((c) => (c.match(/[\p{L}\d]+(_[\p{L}\d]+)+/gu) ?? []).join(' '))];
      }
      for (const code of codes) say(unit, u.key, invented(code, known), code);
    }
  }
  for (const { where, en } of pairs) {
    for (const [, code] of en.matchAll(/`([^`\n]+)`/g)) say('ui', where, invented(code, everything), code);
  }
  return problems;
}

function checkInterface() {
  const problems = [];
  const pairs = swiftPairs();
  for (const { where, en, pt } of pairs) {
    const leak = portugueseLeft(en, 'html', where);
    if (leak) problems.push({ unit: 'ui', key: where, problem: `English looks Portuguese: “${leak}”` });
    if (en === pt && LETTERS.test(en) && en.split(/\s+/).length > 1) problems.push({ unit: 'ui', key: where, problem: 'Portuguese is the English text' });
    let ptProse = visibleProse(pt, 'html');
    for (const phrase of ALLOWED.english ?? []) ptProse = ptProse.split(phrase).join(' ');
    const english = EN_WORDS.exec(ptProse);
    if (english) problems.push({ unit: 'ui', key: where, problem: `Portuguese looks English: “${english[0]}”` });
  }
  return { problems, pairs };
}

// ---------- comandos ----------

function build(pt) {
  const problems = check(pt);
  if (problems.length) {
    report(problems);
    console.error('Resources/en was left as it was. Fix the translations (node tools/sql/i18n.mjs stale) and build again.');
    process.exit(1);
  }
  for (const [unit, list] of Object.entries(pt.units)) {
    const tr = loadTranslation(unit);
    // Trocar um texto do SVG de uma figura desloca os seguintes: vai de trás para a frente.
    for (const u of [...list].reverse()) if (tr[u.key]) u.set(tr[u.key].en);
  }
  translateCases(pt.guide);
  const ptGuide = readFileSync(join(ptDir, 'guide.json'));
  mkdirSync(enDir, { recursive: true });
  // `source` amarra o inglês ao arquivo exato em português de onde ele saiu; um teste confere.
  writeFileSync(join(enDir, 'guide.json'), JSON.stringify({ source: hash(ptGuide.toString('utf8')), ...pt.guide }));
  writeFileSync(join(enDir, 'exercises.json'), JSON.stringify(pt.book));
  writeFileSync(join(enDir, 'labs.json'), JSON.stringify(pt.labs));
  writeFileSync(join(enDir, 'concurrency.json'), readableJSON(pt.concurrency));
  const total = Object.entries(pt.units).reduce((n, [unit]) => n + Object.keys(loadTranslation(unit)).length, 0);
  console.log(`Resources/en: ${total} strings from ${Object.keys(pt.units).length} units`);
}

// O título e as frases de cada caso extra de correção ficam nos dois idiomas no próprio tools/sql/checks.
function translateCases(guide) {
  const checks = loadChecks();
  const visit = (list) => {
    for (const b of list) {
      if (b.type === 'callout') visit(b.blocks);
      if (b.type === 'exercise') b.cases.forEach((c, i) => {
        const source = checks.get(b.id).cases[i];
        c.title = source.en;
        c.says.forEach((r, k) => { r.text = source.says[k].en; });
      });
    }
  };
  for (const ch of guide.chapters) for (const s of ch.sections) visit(s.blocks);
}

function source(pt, unit, out) {
  const list = pt.units[unit];
  if (!list) throw new Error(`no unit ${unit}`);
  const tr = loadTranslation(unit);
  const obj = {};
  for (const u of list) if ((!tr[u.key] && !u.optional) || (tr[u.key] && tr[u.key].src !== hash(u.get()))) obj[u.key] = u.get();
  writeFileSync(out, JSON.stringify(obj, null, 1) + '\n');
  console.log(`${Object.keys(obj).length} of ${list.length} strings of ${unit} need translation → ${out}`);
}

// O arquivo de um tradutor é { chave: inglês, …, "$allow": { chave: "flags" } }; flags é uma lista
// separada por vírgulas de: literals (um literal de SQL é prosa e foi traduzido), code (um <code>
// no meio do texto mudou, entrou ou saiu de propósito), portuguese (palavras em português de propósito: dados, nomes).
function adopt(pt, unit, file) {
  const list = pt.units[unit];
  if (!list) throw new Error(`no unit ${unit}`);
  const given = readJSON(file);
  const allow = given.$allow ?? {};
  delete given.$allow;
  const tr = loadTranslation(unit);
  const byKey = new Map(list.map((u) => [u.key, u]));
  const problems = [];
  for (const [key, en] of Object.entries(given)) {
    const u = byKey.get(key);
    if (!u) { problems.push({ unit, key, problem: 'orphan: no such string in the Portuguese' }); continue; }
    const entry = { src: hash(u.get()), en, ...(allow[key] ? { allow: allow[key] } : {}) };
    const p = entryProblem(u, entry);
    if (p) problems.push({ unit, key, problem: p });
    else tr[key] = entry;
  }
  const ordered = {};
  for (const u of list) if (tr[u.key]) ordered[u.key] = tr[u.key];
  mkdirSync(dirname(unitFile(unit)), { recursive: true });
  writeFileSync(unitFile(unit), JSON.stringify(ordered, null, 1) + '\n');
  const missing = list.filter((u) => !u.optional && !ordered[u.key]).length;
  console.log(`${unit}: stored ${Object.keys(given).length - problems.length} entries; ${missing} of ${list.length} still missing`);
  if (problems.length) { report(problems, 200); process.exit(1); }
}

function stale(pt) {
  for (const p of check(pt)) {
    const u = pt.units[p.unit]?.find((x) => x.key === p.key);
    console.log(`${p.unit}  ${p.key}  ${p.problem}`);
    if (u) console.log(`  pt: ${u.get().slice(0, 400)}`);
    const en = loadTranslation(p.unit)[p.key]?.en;
    if (en) console.log(`  en: ${en.slice(0, 400)}`);
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [cmd, ...args] = process.argv.slice(2);
  const pt = loadPortuguese();
  if (cmd === 'check') {
    const problems = check(pt, args.length ? args : undefined);
    if (!args.length) {
      problems.push(...checkSnippets(pt));
      const ui = checkInterface();
      problems.push(...ui.problems, ...checkNames(pt, ui.pairs));
      console.log(`${ui.pairs.length} interface strings checked`);
    }
    if (problems.length) { report(problems, 200); process.exit(1); }
    console.log('Translations agree with Resources/pt.');
  } else if (cmd === 'build') build(pt);
  else if (cmd === 'source') source(pt, args[0], args[1]);
  else if (cmd === 'adopt') adopt(pt, args[0], args[1]);
  else if (cmd === 'stale') stale(pt);
  else if (cmd === 'units') console.log(Object.entries(pt.units).map(([u, l]) => `${u} ${l.length}`).join('\n'));
  else { console.error('usage: node tools/sql/i18n.mjs check|build|source|adopt|stale|units'); process.exit(2); }
}
