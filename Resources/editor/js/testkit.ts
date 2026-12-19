/* O que os testes das peças do editor usam: abrir um editor com as peças do teste, fotografar a
   tela e conferir casos que o Vim rodou. Carrega depois das peças e dos casos, antes dos testes. */

/* Um caso do Vim por extenso. */
type VimCase = {
  group: string;
  lines: string[];
  at: Pos;
  keys: string;
  after: string[];
  cursor: Pos;
  register: Register;
};

/* O que o Vim mostra depois das teclas, e o que os testes comparam. */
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

/* Um editor com as peças do teste, sobre as linhas (com o \n final de um arquivo) e com o cursor
   em `at`. */
function openEditor(P: TestPieces, lines: string[], at: Pos = { row: 0, col: 0 }, kind: BufferKind = 'pieces'): Editor {
  const ed = new Editor(lines.join('\n') + '\n', P, kind);
  ed.cursor = at;
  ed.want = at.col;
  return ed;
}

/* A foto que a figura "screen" desenha. */
function screenOf(ed: Editor | null): unknown {
  return ed ? { lines: ed.lines(), cursor: ed.cursor, mode: ed.mode } : null;
}

function resultOf(ed: Editor): VimResult {
  return { lines: ed.lines(), cursor: ed.cursor, register: ed.register ?? { text: '', linewise: false } };
}

/* Os rótulos dos passos de checkVim, no idioma dos testes. */
type VimWords = {
  /* "["um dois"], cursor em 0,3: d2w" */
  keys: (c: VimCase) => string;
  /* O que o Vim deixou: o texto, o cursor e o registrador. */
  result: string;
  /* "47 casos iguais aos do Vim" */
  all: (n: number) => string;
};

/* Confere os casos: roda todos em silêncio, e o primeiro que difere do Vim vira dois passos, as
   teclas com a foto da tela e o resultado comparado. Se todos batem, um passo só conta quantos.
   Uma exceção da peça aparece no passo do resultado, que é uma conferência. */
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

/* Lança? Para conferir os erros que uma peça deve dar. */
function throws(action: () => unknown): boolean {
  try {
    action();
    return false;
  } catch {
    return true;
  }
}
