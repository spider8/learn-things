/* Testes das peças no formato do CS 144: cada teste é uma lista de passos, uma ação ou uma
   verificação, e para na primeira verificação que falha. É o mesmo para todo curso de peças e roda
   depois das peças de referência do curso, que o último script delas lista em `var __reference`
   (com o tipo `TestPieces`); os testes de cada checkpoint chegam por test(), e a peça do aluno por
   __tests.run.

   Cada teste roda duas vezes: com a peça do aluno e, à sombra, com a de referência. Os passos
   que observam o estado (o terceiro argumento de t.do) ganham as duas fotos, e a tela compara. */

interface StepAt { file: string; line: number; column: number }

interface TestStep {
  kind: 'do' | 'expect';
  label: string;
  ok: boolean;
  expected?: string;
  actual?: string;
  /* Quando a verificação que falhou compara listas de textos, um item por linha. Numa que passou, só
     actualLines, e só quando a lista é uma árvore. */
  expectedLines?: string[];
  actualLines?: string[];
  /* A exceção que a peça lançou neste passo. */
  error?: string;
  at?: StepAt | null;
  /* A função pronta em que a exceção nasceu, quando não foi no código do aluno. */
  within?: string | null;
  snap?: unknown;
  ref?: unknown;
}

interface TestRun {
  name: string;
  passed: boolean;
  steps: TestStep[];
  logs: string[];
}

type TestBody = (t: TestContext, P: TestPieces) => void;

/* O teste já rodado com a peça do aluno, à espera das fotos da referência. */
interface Mine extends TestRun { body: TestBody }

/* Lançado para encerrar o teste na primeira verificação que falha. */
class TestStop {}

class TestContext {
  readonly steps: TestStep[] = [];
  current: TestStep | null = null;

  constructor(private readonly shadow: boolean) {}

  /* Uma ação na peça. `observe` fotografa o estado depois dela, para a tela comparar. */
  do(label: string, action: () => void, observe?: () => unknown): void {
    const step: TestStep = { kind: 'do', label, ok: true };
    this.steps.push(step);
    this.current = step;
    action();
    if (observe) step.snap = __tests.plain(observe());
    __tests.checkMissing();
    this.current = null;
  }

  expect(label: string, actual: () => unknown, expected: unknown): void {
    const step: TestStep = { kind: 'expect', label, ok: true, expected: __tests.show(expected) };
    this.steps.push(step);
    this.current = step;
    const value = actual();
    __tests.checkMissing();
    this.current = null;
    step.actual = __tests.show(value);
    step.ok = __tests.same(value, expected);
    const lines = __tests.lines(expected, value);
    if (!step.ok) Object.assign(step, lines);
    // Uma árvore certa também se lê em linhas; numa lista só, o recuo dela vira texto entre aspas.
    else if (lines?.actualLines.some(l => /^\s/.test(l))) step.actualLines = lines.actualLines;
    if (!step.ok && !this.shadow) throw new TestStop();
  }
}

/* var, e não const: o Swift lê __tests como propriedade do objeto global. */
var __tests = (() => {
  const REF: TestPieces = __reference;
  const tests: { name: string; body: TestBody }[] = [];

  let lang: 'en' | 'pt' = 'en';
  const t = (en: string, pt: string) => (lang === 'pt' ? pt : en);
  function setLang(l: string): void {
    lang = l === 'pt' ? 'pt' : 'en';
  }

  let logs: string[] = [];
  const console = (() => {
    const out = (prefix: () => string) => (...args: any[]) => {
      if (logs.length >= 200) return;
      const text = args.map(a => (typeof a === 'string' ? a : show(a))).join(' ');
      logs.push(prefix() + (text.length > 600 ? text.slice(0, 600) + '…' : text));
    };
    return {
      log: out(() => ''),
      info: out(() => ''),
      debug: out(() => ''),
      warn: out(() => t('warning: ', 'aviso: ')),
      error: out(() => t('error: ', 'erro: ')),
    };
  })();

  function test(name: string, body: TestBody): void {
    tests.push({ name, body });
  }

  /* Igualdade de valor: objetos com as mesmas chaves e valores, em qualquer ordem. */
  function same(a: unknown, b: unknown): boolean {
    return canonical(a) === canonical(b);
  }

  function canonical(v: unknown): string {
    if (v === undefined) return 'undefined';
    if (typeof v === 'number' && !Number.isFinite(v)) return String(v);
    if (Array.isArray(v)) return '[' + v.map(canonical).join(',') + ']';
    if (v instanceof Map || v instanceof Set) return v.constructor.name + canonical([...v]);
    if (v && typeof v === 'object') {
      const o = v as Record<string, unknown>;
      return '{' + Object.keys(o).filter(k => o[k] !== undefined).sort().map(k => JSON.stringify(k) + ':' + canonical(o[k])).join(',') + '}';
    }
    return JSON.stringify(v) ?? String(v);
  }

  /* Um texto entre aspas. Um caractere repetido 24 vezes ou mais vira "x" × 4055, que mostra quantos
     são, e o resto para em 120 letras. */
  function showText(s: string): string {
    const parts: string[] = [];
    let room = 120;
    let at = 0;
    const add = (piece: string) => {
      if (!piece) return;
      parts.push(quote(piece.length > room ? piece.slice(0, room) + '…' : piece));
      room -= piece.length;
    };
    for (const run of s.matchAll(/([^])\1{23,}/gu)) {
      add(s.slice(at, run.index));
      if (room <= 0) return parts.join(' + ') + (room < 0 ? '' : ' + …');
      parts.push(quote(run[1]) + ' × ' + run[0].length / run[1].length);
      room -= 10;
      at = run.index! + run[0].length;
      if (room <= 0 && at < s.length) return parts.join(' + ') + ' + …';
    }
    add(s.slice(at));
    return parts.join(' + ') || '""';
  }

  /* O JSON escreve o código dos caracteres de controle; aqui também o dos que não se veem ou saem
     como um losango: \ufffd é o que sobra de bytes que não são UTF-8. */
  function quote(s: string): string {
    return JSON.stringify(s).replace(/[\x7f-\xa0\xad\u200b-\u200f\u2028-\u202e\u2060\ufeff\ufffd]/g,
      c => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0'));
  }

  /* Como o valor aparece na tela: texto entre aspas, objetos com espaço depois da vírgula. */
  function show(v: unknown): string {
    if (v === undefined) return 'undefined';
    if (typeof v === 'string') return showText(v);
    if (typeof v === 'number' && !Number.isFinite(v)) return String(v);
    if (typeof v === 'function') return t('a function', 'uma função');
    if (Array.isArray(v)) return '[' + v.map(show).join(', ') + ']';
    /* Sem estes, um Map que devia ser um objeto aparece como { }. */
    if (v instanceof Map) return 'Map { ' + [...v].map(([k, x]) => show(k) + ' → ' + show(x)).join(', ') + ' }';
    if (v instanceof Set) return 'Set { ' + [...v].map(show).join(', ') + ' }';
    if (ArrayBuffer.isView(v) && !(v instanceof DataView)) {
      const items = Array.from(v as Uint8Array);
      return v.constructor.name + ' [' + items.slice(0, 64).join(', ') + (items.length > 64 ? ', …' : '') + ']';
    }
    if (v && typeof v === 'object') {
      const o = v as Record<string, unknown>;
      return '{ ' + Object.keys(o).filter(k => o[k] !== undefined).map(k => k + ': ' + show(o[k])).join(', ') + ' }';
    }
    return String(v);
  }

  /* Uma árvore ou um desenho em listas de textos se lê um item por linha, sem as aspas. Elas voltam
     quando sem elas um item não se distingue: um texto vazio, um espaço no fim, o texto "5" e o
     número 5. */
  function lines(expected: unknown, actual: unknown): { expectedLines: string[]; actualLines: string[] } | null {
    if (!Array.isArray(expected) || !Array.isArray(actual) || !expected.length || !actual.length) return null;
    if (expected.length + actual.length < 3 || !expected.every(x => typeof x === 'string')) return null;
    const clear = (x: unknown) => (typeof x === 'string' ? /\S$/.test(x) && !/[\x00-\x1f]/.test(x) : typeof x === 'object' && x !== null);
    const bare = [...expected, ...actual].every(clear);
    const line = (x: unknown) => (typeof x === 'string' ? (bare ? x : JSON.stringify(x)) : show(x));
    return { expectedLines: expected.map(line), actualLines: actual.map(line) };
  }

  /* As fotos viajam como JSON; o que não for dado simples vira texto. */
  function plain(v: unknown): unknown {
    try {
      return JSON.parse(JSON.stringify(v) ?? 'null');
    } catch {
      return show(v);
    }
  }

  /* Onde a exceção nasceu no arquivo do aluno: "fn@user/x.ts:3:9" no JavaScriptCore,
     "at fn (user/x.ts:3:9)" no V8. */
  function locate(e: any): StepAt | null {
    for (const line of String(e?.stack ?? '').split('\n')) {
      const m = /user\/([^:)\s]+)\.ts:(\d+):(\d+)/.exec(line);
      if (m) return { file: m[1], line: Number(m[2]), column: Number(m[3]) };
    }
    return null;
  }

  /* A função pronta que o código do aluno chamou e que lançou a exceção. No modo estrito, um
     `return getVarint(b, at)` tira a função do aluno da pilha, e só este nome diz por onde ele
     passou. Entre várias, vale a mais perto do aluno. */
  function readyFunction(e: any): string | null {
    if (e === absent || (e instanceof RangeError && /call stack/i.test(String(e.message)))) return null;
    let name: string | null = null;
    for (const line of String(e?.stack ?? '').split('\n')) {
      if (/user\/[^:)\s]+\.ts:/.test(line)) break;
      const m = /(?:^|at (?:new )?)([\w$.]+)(?:@| \()(?:.*\/)?(\w+)\.ts:\d+/.exec(line.trim());
      if (m && !/^(?:tests|harness|testkit|html5lib|\w+cases)$/.test(m[2])) name = m[1];
    }
    return name;
  }

  function describe(e: any): string {
    if (e instanceof RangeError && /call stack/i.test(String(e.message))) {
      return t(
        'RangeError: infinite recursion (call stack overflow)',
        'RangeError: recursão sem fim (a pilha de chamadas estourou)',
      );
    }
    return String(e?.name ?? 'Error') + ': ' + String(e?.message ?? e);
  }

  /* As peças do checkpoint vêm do aluno; as outras, da referência. Uma peça que o arquivo não
     define não cai na referência: vira um erro que diz o que falta. */
  function piecesFor(exports: Record<string, any>[], own: string[]): TestPieces {
    const P: Record<string, any> = { ...REF };
    for (const name of own) {
      const mine = exports.map(e => e[name]).find(v => typeof v === 'function' && v !== (REF as any)[name]);
      P[name] = mine ?? missing(name);
    }
    return P as TestPieces;
  }

  function missing(name: string) {
    return function () {
      absent = new ReferenceError(t('your file does not define ', 'o seu arquivo não define ') + name);
      throw absent;
    };
  }

  /* A falta de uma peça que o teste chamou. Um teste que espera um erro engole o de cima, e um
     arquivo vazio passaria nele: o passo confere de novo depois da chamada. */
  let absent: ReferenceError | null = null;
  function checkMissing(): void {
    if (absent) throw absent;
  }

  /* A exceção que o motor lança por um engano no código (um nome que não existe, um método de
     undefined, recursão sem fim), e não a que a peça lança de propósito. O teste que espera um erro
     a lança de novo, para a tela dizer qual é. Um TypeError escrito pelo aluno conta como dele: só
     o do motor traz o trecho do código (JavaScriptCore) ou uma destas frases (V8). */
  function isMistake(e: any): boolean {
    if (e instanceof ReferenceError) return true;
    const message = String(e?.message ?? '');
    if (e instanceof RangeError) return /call stack/i.test(message);
    return e instanceof TypeError
      && /\((?:evaluating|In|near) '|readonly property|Cannot (?:read|set) propert|is not (?:a function|iterable|a constructor)|constant variable/.test(message);
  }

  /* A metade do aluno. O app chama runMine e withReference em separado, para a referência não
     gastar o prazo da peça do aluno. */
  function runMine(index: number, exports: Record<string, any>[], own: string[], language?: string): Mine {
    if (language) setLang(language);
    const { name, body } = tests[index];
    logs = [];
    absent = null;
    const tCtx = new TestContext(false);
    let passed = true;
    try {
      body(tCtx, piecesFor(exports, own));
      checkMissing();
    } catch (e) {
      passed = false;
      if (!(e instanceof TestStop)) {
        const step = tCtx.current ?? { kind: 'do' as const, label: t('error outside a step', 'erro fora de um passo'), ok: false };
        if (!tCtx.current) tCtx.steps.push(step);
        step.ok = false;
        step.error = describe(e);
        step.at = locate(e);
        step.within = readyFunction(e);
      }
    }
    return { name, body, passed: passed && tCtx.steps.every(s => s.ok), steps: tCtx.steps, logs };
  }

  /* O mesmo teste com a referência: junta as fotos dela aos passos do aluno e devolve o resultado. */
  function withReference({ body, ...mine }: Mine): string {
    absent = null;
    const shadow = new TestContext(true);
    try {
      body(shadow, REF);
    } catch {
      /* A referência passa em todos os testes; os testes do app garantem isso. */
    }
    const refSnaps = shadow.steps.filter(s => s.snap !== undefined).map(s => s.snap);
    let k = 0;
    for (const step of mine.steps) {
      if (step.snap !== undefined) step.ref = refSnaps[k++];
    }
    /* Meio par substituto (metade de um emoji) sai como \\ud83d, que o JSONDecoder do Swift recusa e
       levaria o checkpoint inteiro. Com a barra dobrada, a tela mostra o código. */
    return JSON.stringify(mine).replace(/\\(?:u(d[89a-f][0-9a-f]{2})|.)/g, (all, half) => (half ? '\\\\u' + half : all));
  }

  /* As duas metades de uma vez, para as ferramentas do Node. */
  function run(index: number, exports: Record<string, any>[], own: string[], language?: string): string {
    return withReference(runMine(index, exports, own, language));
  }

  return { test, run, runMine, withReference, checkMissing, isMistake, setLang, t, same, show, lines, plain, console, count: () => tests.length, names: () => JSON.stringify(tests.map(t => t.name)) };
})();

var test = __tests.test;
