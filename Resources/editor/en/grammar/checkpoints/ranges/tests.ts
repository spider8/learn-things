// Range tests. A motion here is written by hand: where it goes and its kind.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

const at = (row: number, col: number): Pos => ({ row, col });

function range(t: TestContext, P: TestPieces, lines: string[], from: Pos, to: Pos, kind: Kind, op: string, expected: Range | null): void {
  const ed = openEditor(P, lines, from);
  const label = `${JSON.stringify(lines)}: ${op} ${'from'} ${from.row},${from.col} ${'to'} ${to.row},${to.col} ${kind}`;
  t.expect(label, () => P.operatorRange(ed.doc, from, { to, kind, want: to.col, ok: true }, op), expected);
}

test('An exclusive range leaves its end out', (t, P) => {
  range(t, P, ['um dois'], at(0, 0), at(0, 3), 'exclusive', 'd', { kind: 'chars', start: at(0, 0), end: at(0, 3) });
  range(t, P, ['um dois'], at(0, 5), at(0, 3), 'exclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(0, 5) });
  range(t, P, ['um dois', 'tres'], at(1, 2), at(0, 3), 'exclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(1, 2) });
});

test('An inclusive range takes its last character', (t, P) => {
  range(t, P, ['um dois'], at(0, 0), at(0, 1), 'inclusive', 'd', { kind: 'chars', start: at(0, 0), end: at(0, 2) });
  range(t, P, ['um dois'], at(0, 3), at(0, 3), 'inclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(0, 4) });
  range(t, P, ['um dois'], at(0, 3), at(0, 6), 'inclusive', 'y', { kind: 'chars', start: at(0, 3), end: at(0, 7) });
  range(t, P, ['', 'um'], at(0, 0), at(0, 0), 'inclusive', 'd', { kind: 'chars', start: at(0, 0), end: at(0, 0) });
  range(t, P, ['um', ''], at(0, 1), at(1, 0), 'inclusive', 'y', { kind: 'chars', start: at(0, 1), end: at(1, 0) });
});

test('A linewise range is whole lines', (t, P) => {
  range(t, P, ['um', 'dois', 'tres'], at(0, 1), at(2, 0), 'linewise', 'd', { kind: 'lines', first: 0, last: 2, start: at(0, 1) });
  range(t, P, ['um', 'dois', 'tres'], at(2, 3), at(1, 0), 'linewise', 'y', { kind: 'lines', first: 1, last: 2, start: at(1, 0) });
});

test('Nothing between the ends is no range', (t, P) => {
  range(t, P, ['um dois'], at(0, 2), at(0, 2), 'exclusive', 'd', null);
  range(t, P, ['um dois'], at(0, 0), at(0, 0), 'exclusive', 'c', null);
});

test('An exclusive range that ends in column 0 stops at the line above', (t, P) => {
  range(t, P, ['um dois', 'tres'], at(0, 3), at(1, 0), 'exclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(0, 7) });
  range(t, P, ['um dois', 'tres'], at(0, 3), at(1, 0), 'exclusive', 'y', { kind: 'chars', start: at(0, 3), end: at(0, 7) });
  range(t, P, ['  um', 'tres'], at(0, 2), at(1, 0), 'exclusive', 'd', { kind: 'lines', first: 0, last: 0, start: at(0, 2) });
  range(t, P, ['  um', 'tres'], at(0, 2), at(1, 0), 'exclusive', 'c', { kind: 'lines', first: 0, last: 0, start: at(0, 2) });
  range(t, P, ['  um', 'tres'], at(0, 2), at(1, 0), 'exclusive', 'y', { kind: 'lines', first: 0, last: 0, start: at(0, 2) });
});

test('A d over lines from the indent to an end takes whole lines', (t, P) => {
  range(t, P, ['  um', 'dois'], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
  range(t, P, ['  um', 'dois  '], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
  range(t, P, ['  um', 'dois x'], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
  range(t, P, ['  um', 'dois'], at(0, 3), at(1, 3), 'inclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(1, 4) });
  range(t, P, ['  um', 'dois \t'], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
  range(t, P, ['  um', 'dois  '], at(0, 2), at(1, 4), 'exclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
});

test('That rule is only for d: c and y keep the characters', (t, P) => {
  range(t, P, ['  um', 'dois'], at(0, 2), at(1, 3), 'inclusive', 'c', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
  range(t, P, ['  um', 'dois  '], at(0, 2), at(1, 3), 'inclusive', 'c', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
  range(t, P, ['  um', 'dois'], at(0, 2), at(1, 3), 'inclusive', 'y', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
});

test('Operators cover what Vim covers', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops'), words);
});
