// en: Operator tests. Ranges are written by hand here; the picture shows the text and the cursor after each step.
// pt: Testes dos operadores. Os trechos são escritos à mão aqui; a figura mostra o texto e o cursor depois de cada passo.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

const at = (row: number, col: number): Pos => ({ row, col });
const chars = (start: Pos, end: Pos): Range => ({ kind: 'chars', start, end });
const lines = (first: number, last: number, start: Pos): Range => ({ kind: 'lines', first, last, start });

function show(r: Range): string {
  return r.kind === 'chars' ? `${r.start.row},${r.start.col}–${r.end.row},${r.end.col}` : T(`lines ${r.first}–${r.last}`, `linhas ${r.first}–${r.last}`);
}

function operate(t: TestContext, P: TestPieces, text: string[], op: string, range: Range, expected: { lines: string[]; cursor: Pos; register: Register | null }): void {
  const ed = openEditor(P, text, range.start);
  let result: { cursor: Pos; register: Register | null } | null = null;
  t.do(`${JSON.stringify(text)}: applyOperator(doc, '${op}', ${show(range)})`, () => {
    result = P.applyOperator(ed.doc, op, range);
  }, () => ({ lines: ed.lines(), cursor: result ? result.cursor : range.start, mode: op === 'c' ? 'insert' : 'normal' }));
  t.expect(T('text, cursor and register', 'texto, cursor e registrador'), () => ({ lines: ed.lines(), cursor: result?.cursor ?? null, register: result?.register ?? null }), expected);
}

function paste(t: TestContext, P: TestPieces, text: string[], cursor: Pos, register: Register, above: boolean, count: number, expected: { lines: string[]; cursor: Pos }): void {
  const ed = openEditor(P, text, cursor);
  let moved: Pos | null = null;
  t.do(`${JSON.stringify(text)} ${cursor.row},${cursor.col}: ${count > 1 ? count : ''}${above ? 'P' : 'p'} ${JSON.stringify(register.text)}${register.linewise ? T(' (lines)', ' (linhas)') : ''}`, () => {
    moved = P.put(ed.doc, cursor, register, above, count);
  }, () => ({ lines: ed.lines(), cursor: moved ?? cursor, mode: 'normal' }));
  t.expect(T('text and cursor', 'texto e cursor'), () => ({ lines: ed.lines(), cursor: moved }), expected);
}

test(T('d takes the characters to the register', 'd leva os caracteres para o registrador'), (t, P) => {
  operate(t, P, ['um dois'], 'd', chars(at(0, 0), at(0, 3)), { lines: ['dois'], cursor: at(0, 0), register: { text: 'um ', linewise: false } });
  operate(t, P, ['um', 'dois'], 'd', chars(at(0, 1), at(1, 2)), { lines: ['uis'], cursor: at(0, 1), register: { text: 'm\ndo', linewise: false } });
});

test(T('y copies, and c deletes like d', 'y copia, e c apaga como o d'), (t, P) => {
  operate(t, P, ['um dois'], 'y', chars(at(0, 3), at(0, 7)), { lines: ['um dois'], cursor: at(0, 3), register: { text: 'dois', linewise: false } });
  operate(t, P, ['um dois'], 'c', chars(at(0, 3), at(0, 7)), { lines: ['um '], cursor: at(0, 3), register: { text: 'dois', linewise: false } });
});

test(T('Whole lines go with their newline', 'Linhas inteiras vão com a quebra delas'), (t, P) => {
  operate(t, P, ['um', '  dois', 'tres'], 'd', lines(0, 0, at(0, 1)), { lines: ['  dois', 'tres'], cursor: at(0, 2), register: { text: 'um\n', linewise: true } });
  operate(t, P, ['um', '  dois', 'tres'], 'd', lines(2, 2, at(2, 0)), { lines: ['um', '  dois'], cursor: at(1, 2), register: { text: 'tres\n', linewise: true } });
  operate(t, P, ['um', 'dois'], 'd', lines(0, 1, at(0, 0)), { lines: [''], cursor: at(0, 0), register: { text: 'um\ndois\n', linewise: true } });
  operate(t, P, ['um', 'dois'], 'y', lines(0, 1, at(0, 1)), { lines: ['um', 'dois'], cursor: at(0, 1), register: { text: 'um\ndois\n', linewise: true } });
});

test(T('cc leaves an empty line to type in', 'cc deixa uma linha vazia para digitar'), (t, P) => {
  operate(t, P, ['um', 'dois', 'tres'], 'c', lines(1, 1, at(1, 2)), { lines: ['um', '', 'tres'], cursor: at(1, 0), register: { text: 'dois\n', linewise: true } });
});

test(T('Nothing to take', 'Nada para levar'), (t, P) => {
  operate(t, P, [''], 'd', lines(0, 0, at(0, 0)), { lines: [''], cursor: at(0, 0), register: null });
  operate(t, P, ['', 'um'], 'd', chars(at(0, 0), at(0, 0)), { lines: ['', 'um'], cursor: at(0, 0), register: null });
  operate(t, P, ['', 'um'], 'y', chars(at(0, 0), at(0, 0)), { lines: ['', 'um'], cursor: at(0, 0), register: { text: '', linewise: false } });
  operate(t, P, ['', 'um'], 'c', chars(at(0, 0), at(0, 0)), { lines: ['', 'um'], cursor: at(0, 0), register: { text: '', linewise: false } });
  operate(t, P, [''], 'c', lines(0, 0, at(0, 0)), { lines: [''], cursor: at(0, 0), register: null });
});

test(T('p puts characters after the cursor, P before', 'p cola caracteres depois do cursor, P antes'), (t, P) => {
  const reg = { text: 'XY', linewise: false };
  paste(t, P, ['abc'], at(0, 1), reg, false, 1, { lines: ['abXYc'], cursor: at(0, 3) });
  paste(t, P, ['abc'], at(0, 1), reg, true, 1, { lines: ['aXYbc'], cursor: at(0, 2) });
  paste(t, P, ['abc'], at(0, 1), reg, false, 2, { lines: ['abXYXYc'], cursor: at(0, 5) });
  paste(t, P, [''], at(0, 0), reg, false, 1, { lines: ['XY'], cursor: at(0, 1) });
  paste(t, P, ['abc'], at(0, 1), { text: 'x\ny', linewise: false }, false, 1, { lines: ['abx', 'yc'], cursor: at(0, 2) });
  paste(t, P, ['abc'], at(0, 1), { text: 'x\ny', linewise: false }, true, 1, { lines: ['ax', 'ybc'], cursor: at(0, 1) });
});

test(T('Lines go below with p, above with P', 'Linhas vão para baixo com p, para cima com P'), (t, P) => {
  const reg = { text: '  novo\n', linewise: true };
  paste(t, P, ['um', 'dois'], at(0, 1), reg, false, 1, { lines: ['um', '  novo', 'dois'], cursor: at(1, 2) });
  paste(t, P, ['um', 'dois'], at(0, 1), reg, true, 1, { lines: ['  novo', 'um', 'dois'], cursor: at(0, 2) });
  paste(t, P, ['um', 'dois'], at(1, 0), reg, false, 2, { lines: ['um', 'dois', '  novo', '  novo'], cursor: at(2, 2) });
  paste(t, P, ['um'], at(0, 0), { text: '', linewise: false }, false, 1, { lines: ['um'], cursor: at(0, 0) });
});

test(T('Operators and puts do what Vim does', 'Operadores e colagens fazem o que o Vim faz'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'put'), words);
});
