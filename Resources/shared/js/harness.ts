/* Piece tests in the CS 144 format: each test is a list of steps, an action or a check, and stops
   at the first check that fails. It is the same for every piece course and runs after the course's
   reference pieces, which the last of their scripts lists in `var __reference` (with the type
   `TestPieces`); each checkpoint's tests arrive through test(), and the learner's piece through
   __tests.run.

   Each test runs twice: with the learner's piece and, in the shadow, with the reference one. The
   steps that observe the state (the third argument of t.do) get both snapshots, and the screen
   compares them. */

interface StepAt { file: string; line: number; column: number }

interface TestStep {
  kind: 'do' | 'expect';
  label: string;
  ok: boolean;
  expected?: string;
  actual?: string;
  /* When the check that failed compares lists of texts, one item per line. In one that passed, only
     actualLines, and only when the list is a tree. */
  expectedLines?: string[];
  actualLines?: string[];
  /* The exception the piece threw at this step. */
  error?: string;
  at?: StepAt | null;
  /* The built-in function where the exception arose, when it was not in the learner's code. */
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

/* The test already run with the learner's piece, waiting for the reference snapshots. */
interface Mine extends TestRun { body: TestBody }

/* Thrown to end the test at the first check that fails. */
class TestStop {}

class TestContext {
  readonly steps: TestStep[] = [];
  current: TestStep | null = null;

  constructor(private readonly shadow: boolean) {}

  /* An action on the piece. `observe` takes a snapshot of the state after it, for the screen to compare. */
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
    // A correct tree also reads as lines; in a flat list, its indentation turns into text in quotes.
    else if (lines?.actualLines.some(l => /^\s/.test(l))) step.actualLines = lines.actualLines;
    if (!step.ok && !this.shadow) throw new TestStop();
  }
}

/* var, not const: Swift reads __tests as a property of the global object. */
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

  /* Value equality: objects with the same keys and values, in any order. */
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

  /* A text in quotes. A character repeated 24 times or more becomes "x" × 4055, which shows how
     many there are, and the rest stops at 120 letters. */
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

  /* JSON writes the code of control characters; here also that of the ones that are invisible or
     come out as a diamond: \ufffd is what is left of bytes that are not UTF-8. */
  function quote(s: string): string {
    return JSON.stringify(s).replace(/[\x7f-\xa0\xad\u200b-\u200f\u2028-\u202e\u2060\ufeff\ufffd]/g,
      c => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0'));
  }

  /* How the value appears on screen: text in quotes, objects with a space after the comma. */
  function show(v: unknown): string {
    if (v === undefined) return 'undefined';
    if (typeof v === 'string') return showText(v);
    if (typeof v === 'number' && !Number.isFinite(v)) return String(v);
    if (typeof v === 'function') return t('a function', 'uma função');
    if (Array.isArray(v)) return '[' + v.map(show).join(', ') + ']';
    /* Without these, a Map that should be an object appears as { }. */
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

  /* A tree or a drawing in lists of texts reads as one item per line, without the quotes. They come
     back when without them an item cannot be told apart: an empty text, a trailing space, the text
     "5" and the number 5. */
  function lines(expected: unknown, actual: unknown): { expectedLines: string[]; actualLines: string[] } | null {
    if (!Array.isArray(expected) || !Array.isArray(actual) || !expected.length || !actual.length) return null;
    if (expected.length + actual.length < 3 || !expected.every(x => typeof x === 'string')) return null;
    const clear = (x: unknown) => (typeof x === 'string' ? /\S$/.test(x) && !/[\x00-\x1f]/.test(x) : typeof x === 'object' && x !== null);
    const bare = [...expected, ...actual].every(clear);
    const line = (x: unknown) => (typeof x === 'string' ? (bare ? x : JSON.stringify(x)) : show(x));
    return { expectedLines: expected.map(line), actualLines: actual.map(line) };
  }

  /* Snapshots travel as JSON; whatever is not plain data becomes text. */
  function plain(v: unknown): unknown {
    try {
      return JSON.parse(JSON.stringify(v) ?? 'null');
    } catch {
      return show(v);
    }
  }

  /* Where the exception arose in the learner's file: "fn@user/x.ts:3:9" in JavaScriptCore, "at fn
     (user/x.ts:3:9)" in V8. */
  function locate(e: any): StepAt | null {
    for (const line of String(e?.stack ?? '').split('\n')) {
      const m = /user\/([^:)\s]+)\.ts:(\d+):(\d+)/.exec(line);
      if (m) return { file: m[1], line: Number(m[2]), column: Number(m[3]) };
    }
    return null;
  }

  /* The built-in function that the learner's code called and that threw the exception. In strict
     mode, a `return getVarint(b, at)` takes the learner's function off the stack, and only this
     name tells where it went through. Among several, the one closest to the learner counts. */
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

  /* The checkpoint's pieces come from the learner; the others, from the reference. A piece the file
     does not define does not fall back to the reference: it becomes an error that says what is
     missing. */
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

  /* The absence of a piece that the test called. A test that expects an error swallows the one
     above, and an empty file would pass it: the step checks again after the call. */
  let absent: ReferenceError | null = null;
  function checkMissing(): void {
    if (absent) throw absent;
  }

  /* The exception the engine throws for a mistake in the code (a name that does not exist, a method
     of undefined, endless recursion), not the one the piece throws on purpose. The test that
     expects an error throws it again, so the screen says which one it is. A TypeError written by
     the learner counts as theirs: only the engine's carries the code snippet (JavaScriptCore) or
     one of these sentences (V8). */
  function isMistake(e: any): boolean {
    if (e instanceof ReferenceError) return true;
    const message = String(e?.message ?? '');
    if (e instanceof RangeError) return /call stack/i.test(message);
    return e instanceof TypeError
      && /\((?:evaluating|In|near) '|readonly property|Cannot (?:read|set) propert|is not (?:a function|iterable|a constructor)|constant variable/.test(message);
  }

  /* The learner's half. The app calls runMine and withReference separately, so that the reference
     does not spend the learner piece's deadline. */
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

  /* The same test with the reference: adds its snapshots to the learner's steps and returns the result. */
  function withReference({ body, ...mine }: Mine): string {
    absent = null;
    const shadow = new TestContext(true);
    try {
      body(shadow, REF);
    } catch {
      /* The reference passes every test; the app's tests guarantee it. */
    }
    const refSnaps = shadow.steps.filter(s => s.snap !== undefined).map(s => s.snap);
    let k = 0;
    for (const step of mine.steps) {
      if (step.snap !== undefined) step.ref = refSnaps[k++];
    }
    /* Half a surrogate pair (half of an emoji) comes out as \\ud83d, which Swift's JSONDecoder
       rejects and would take the whole checkpoint with it. With the backslash doubled, the screen
       shows the code. */
    return JSON.stringify(mine).replace(/\\(?:u(d[89a-f][0-9a-f]{2})|.)/g, (all, half) => (half ? '\\\\u' + half : all));
  }

  /* Both halves at once, for the Node tools. */
  function run(index: number, exports: Record<string, any>[], own: string[], language?: string): string {
    return withReference(runMine(index, exports, own, language));
  }

  return { test, run, runMine, withReference, checkMissing, isMistake, setLang, t, same, show, lines, plain, console, count: () => tests.length, names: () => JSON.stringify(tests.map(t => t.name)) };
})();

var test = __tests.test;
