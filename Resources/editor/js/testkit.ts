/* What the tests of the editor pieces use: opening an editor with the test's pieces, taking a
   snapshot of the screen and checking cases that Vim ran. Loads after the pieces and the cases,
   before the tests. */

/* A Vim case spelled out. */
type VimCase = {
  group: string;
  lines: string[];
  at: Pos;
  keys: string;
  after: string[];
  cursor: Pos;
  register: Register;
};

/* What Vim shows after the keys, and what the tests compare. */
type VimResult = { lines: string[]; cursor: Pos; register: Register };

function vimCases(test: (c: VimCase) => boolean): VimCase[] {
  return VIM_CASES.map(([group, lines, row, col, keys, after, arow, acol, reg, linewise]) => ({
    group,
    lines,
    at: { row, col },
    keys,
    after,
    cursor: { row: arow, col: acol },
    register: { text: reg, linewise: reg !== '' && linewise },
  })).filter(test);
}

/* An editor with the test's pieces, over the lines (with a file's final \n) and with the cursor at
   `at`. */
function openEditor(P: TestPieces, lines: string[], at: Pos = { row: 0, col: 0 }, kind: BufferKind = 'pieces'): Editor {
  const ed = new Editor(lines.join('\n') + '\n', P, kind);
  ed.cursor = at;
  ed.want = at.col;
  return ed;
}

/* The snapshot that the "screen" figure draws. */
function screenOf(ed: Editor | null): unknown {
  return ed ? { lines: ed.lines(), cursor: ed.cursor, mode: ed.mode } : null;
}

function resultOf(ed: Editor): VimResult {
  return { lines: ed.lines(), cursor: ed.cursor, register: ed.register ?? { text: '', linewise: false } };
}

/* The labels of the checkVim steps, in the tests' language. */
type VimWords = {
  /* "["um dois"], cursor at 0,3: d2w" */
  keys: (c: VimCase) => string;
  /* What Vim left: the text, the cursor and the register. */
  result: string;
  /* "47 cases identical to Vim's" */
  all: (n: number) => string;
};

/* Checks the cases: runs them all silently, and the first one that differs from Vim becomes two
   steps, the keys with the screen snapshot and the compared result. If all match, a single step
   reports how many. An exception from the piece shows up in the result step, which is a check. */
function checkVim(t: TestContext, P: TestPieces, cases: VimCase[], words: VimWords, kind: BufferKind = 'pieces'): void {
  for (const c of cases) {
    let ed: Editor | null = null;
    let error: unknown = null;
    let result: VimResult | null = null;
    try {
      ed = openEditor(P, c.lines, c.at, kind);
      ed.send(c.keys);
      result = resultOf(ed);
    } catch (e) {
      error = e;
    }
    const expected: VimResult = { lines: c.after, cursor: c.cursor, register: c.register };
    if (!error && __tests.same(result, expected)) continue;
    t.do(words.keys(c), () => {}, () => screenOf(ed));
    t.expect(words.result, () => {
      if (error) throw error;
      return result;
    }, expected);
    return;
  }
  t.expect(words.all(cases.length), () => cases.length, cases.length);
}

/* Does it throw? To check the errors a piece must raise. */
function throws(action: () => unknown): boolean {
  try {
    action();
    return false;
  } catch {
    return true;
  }
}
