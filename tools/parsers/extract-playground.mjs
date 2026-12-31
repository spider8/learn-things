// Extracts from the "Playground de descida recursiva" artifact the exercises and the JS runtime the
// app runs in JavaScriptCore.
//   node tools/parsers/extract-playground.mjs
// Reads tools/parsers/sources/playground-descida-recursiva.html and writes the content to
// Resources/parsers/pt/ and the runtime to Resources/parsers/js/. The files in en/ are the
// translation, maintained by hand.
import { readFileSync, writeFileSync, mkdirSync, copyFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import { writeJs } from './write-js.mjs';

// The tools live in tools/parsers; the course content, in Resources/parsers.
const tools = dirname(fileURLToPath(import.meta.url));
const course = join(tools, '../../Resources/parsers');
const source = readFileSync(join(tools, 'sources/playground-descida-recursiva.html'), 'utf8');

// The original is a web playground, with an editor that checks types and suggests methods. The
// app's editor suggests the methods but doesn't check types, and the library has a screen of its
// own.
const WEB_WORDING = [
  [' Se uma função devolver o tipo errado, o editor sublinha.', ' Os tipos são só documentação: o app os remove antes de rodar e não confere se batem.'],
  ['O botão <b>Biblioteca</b>, acima do editor, abre o código-fonte inteiro, e a aba <b>Guia da biblioteca</b>, aqui em cima, explica método por método. Ao digitar <code>s.</code> no editor, ele sugere os métodos com a explicação de cada um.',
    'A tela <b>Biblioteca do Scanner</b>, na seção Referência da barra lateral, explica método por método e mostra o código-fonte inteiro. Ao digitar <code>s.</code> no editor, aparece a lista dos métodos com a explicação de cada um: Tab ou ↩ aceita, Esc fecha e ⌃Espaço abre a lista de novo.'],
  ['detector do playground', 'detector do app'],
  ['O playground oferece', 'A biblioteca oferece'],
  ['<code>JSON.parse</code> do seu navegador', '<code>JSON.parse</code> do JavaScriptCore, o motor que roda o seu código'],
  ['O serviço de linguagem do TypeScript, que roda dentro do editor deste playground, analisa',
    'O serviço de linguagem do TypeScript, que roda dentro de editores como o VS Code, analisa'],  ['Rode os testes (Ctrl ou ⌘ + Enter)', 'Rode os testes (⌘↩)'],
];
const html = WEB_WORDING.reduce((text, [web, native]) => {
  if (!text.includes(web)) throw new Error(`passage not found in the original: ${web}`);
  return text.replace(web, native);
}, source);

function script(id) {
  const re = new RegExp(`<script[^>]*id="${id}"[^>]*>([\\s\\S]*?)</script>`);
  const m = re.exec(html);
  if (!m) throw new Error(`script #${id} not found`);
  return m[1];
}

const out = course;
mkdirSync(join(out, 'js'), { recursive: true });
mkdirSync(join(out, 'pt'), { recursive: true });

for (const [id, file] of [
  ['src-runtime', 'runtime.js'],
  ['src-scanner', 'scanner.js'],
  ['src-harness', 'harness.js'],
  ['src-shared', 'shared.js'],
]) {
  writeJs(file, script(id).replace(/^\n/, ''));
}
// The TypeScript library is only read on the Biblioteca screen; the comments are translated.
for (const [id, file] of [['src-scanner-ts', 'scanner.ts'], ['src-dts', 'scanner.d.ts']]) {
  writeFileSync(join(out, 'pt', file), script(id).replace(/^\n/, ''));
}
// TCP uses the same sucrase; there is only one copy, in Resources/shared.
copyFileSync(join(tools, 'sources/sucrase.js'), join(course, '../shared/js/sucrase.js'));

const ctx = { module: { exports: {} } };
vm.createContext(ctx);
vm.runInContext(script('src-exercises'), ctx);
vm.runInContext(script('src-shared'), ctx);
const { EXERCISES, MODULES, REF } = ctx.module.exports;
// The expected value is formatted by the same __fmt that formats the actual one: that way both come
// out with the same key order and the same line breaks.
const fmt = (v, pretty) => vm.runInContext('__fmt', ctx)(v, pretty);

// `marks` is a function in the artifact. All the existing ones only read a numeric field of the
// result; we keep the field name.
const exercises = EXERCISES.map((ex) => {
  const copy = { ...ex };
  copy.tests = ex.tests.map((t) => ('out' in t ? { ...t, outShort: fmt(t.out, false), outPretty: fmt(t.out, true) } : t));
  if (typeof ex.marks === 'function') {
    const field = /v\.(\w+)/.exec(ex.marks.toString());
    if (!field) throw new Error(`marks of ${ex.id} does not follow the v.field format`);
    copy.marksField = field[1];
    delete copy.marks;
  }
  for (const [k, v] of Object.entries(copy)) {
    if (typeof v === 'function') throw new Error(`${ex.id}.${k} is a function and does not become JSON`);
  }
  return copy;
});

const json = JSON.stringify({ modules: MODULES, reference: REF, exercises }, null, 1);
// Checks that nothing was lost in the round trip (NaN, Infinity and undefined vanish in JSON).
const back = JSON.parse(json);
for (const [i, ex] of exercises.entries()) {
  if (JSON.stringify(ex.tests.map((t) => t.out)) !== JSON.stringify(back.exercises[i].tests.map((t) => t.out))) {
    throw new Error(`tests of ${ex.id} change in the JSON`);
  }
}
writeFileSync(join(out, 'pt/exercises.json'), json);

// The tables of the artifact's Guia tab (the Scanner's Library in the app) are in the main script,
// between PICK and codeBlock; they run on their own because they are just data.
const guideStart = html.indexOf('const PICK = [');
const guideEnd = html.indexOf('const codeBlock', guideStart);
if (guideStart < 0 || guideEnd < 0) throw new Error('library guide tables not found');
const lib = {};
vm.createContext(lib);
vm.runInContext(html.slice(guideStart, guideEnd) + '\n;this.out = { PICK, MISTAKES, SC, TSMAP };', lib);
const { PICK, MISTAKES, SC, TSMAP } = lib.out;
const library = {
  pick: PICK.map(([grammar, situation, code]) => ({ grammar, situation, code })),
  mistakes: MISTAKES.map(([title, code, why, fix]) => ({ title, code, why, fix })),
  methods: SC.map(([key, signature, kind, what, returns, use, example, care]) => ({ key, signature, kind, what, returns, use, example, care })),
  tokenStream: TSMAP.map(([scanner, scannerReturns, tokenStream, difference]) => ({ scanner, scannerReturns, tokenStream, difference })),
};
writeFileSync(join(out, 'pt/library.json'), JSON.stringify(library, null, 1));

const tests = exercises.reduce((n, ex) => n + ex.tests.length, 0);
console.log(`${exercises.length} exercises, ${tests} tests, ${MODULES.length} modules; library: ${SC.length} methods, ${MISTAKES.length} common mistakes`);
