// Insert mode tests. Each step shows the text and the cursor, as a bar between characters.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

const at = (row: number, col: number): Pos => ({ row, col });

// Runs one piece on a fresh editor, pictures the text and the cursor it returned, and checks them.
function check(t: TestContext, P: TestPieces, lines: string[], cursor: Pos, label: string, run: (doc: Doc, cursor: Pos) => Pos, expected: { lines?: string[]; cursor: Pos }, mode = 'insert'): void {
  const ed = openEditor(P, lines, cursor);
  let moved: Pos | null = null;
  t.do(`${JSON.stringify(lines)} ${cursor.row},${cursor.col}: ${label}`, () => {
    moved = run(ed.doc, cursor);
  }, () => ({ lines: ed.lines(), cursor: moved ?? cursor, mode }));
  if (expected.lines) t.expect('the text', () => ed.lines(), expected.lines);
  t.expect('the cursor', () => moved, expected.cursor);
}

test('i, a, I and A choose where typing starts', (t, P) => {
  const line = ['  um'];
  check(t, P, line, at(0, 2), 'i', (d, c) => P.startInsert(d, c, 'i'), { cursor: at(0, 2) });
  check(t, P, line, at(0, 2), 'a', (d, c) => P.startInsert(d, c, 'a'), { cursor: at(0, 3) });
  check(t, P, line, at(0, 3), 'I', (d, c) => P.startInsert(d, c, 'I'), { cursor: at(0, 2) });
  check(t, P, ['   '], at(0, 0), 'I', (d, c) => P.startInsert(d, c, 'I'), { cursor: at(0, 3) });
  check(t, P, line, at(0, 0), 'A', (d, c) => P.startInsert(d, c, 'A'), { cursor: at(0, 4) });
  check(t, P, [''], at(0, 0), 'a', (d, c) => P.startInsert(d, c, 'a'), { cursor: at(0, 0) });
});

test('o and O open a line', (t, P) => {
  check(t, P, ['um', 'dois'], at(0, 1), 'o', (d, c) => P.startInsert(d, c, 'o'), { lines: ['um', '', 'dois'], cursor: at(1, 0) });
  check(t, P, ['um', 'dois'], at(0, 1), 'O', (d, c) => P.startInsert(d, c, 'O'), { lines: ['', 'um', 'dois'], cursor: at(0, 0) });
  check(t, P, ['um'], at(0, 0), 'o', (d, c) => P.startInsert(d, c, 'o'), { lines: ['um', ''], cursor: at(1, 0) });
});

test('A typed character goes before the cursor', (t, P) => {
  check(t, P, ['um'], at(0, 1), 'x', (d, c) => P.insertKey(d, c, 'x'), { lines: ['uxm'], cursor: at(0, 2) });
  check(t, P, ['um'], at(0, 2), 'ç', (d, c) => P.insertKey(d, c, 'ç'), { lines: ['umç'], cursor: at(0, 3) });
  check(t, P, ['um'], at(0, 0), '<Tab>', (d, c) => P.insertKey(d, c, '<Tab>'), { lines: ['\tum'], cursor: at(0, 1) });
  check(t, P, ['um'], at(0, 1), '<Del>, which this course ignores', (d, c) => P.insertKey(d, c, '<Del>'), { lines: ['um'], cursor: at(0, 1) });
  check(t, P, ['um'], at(0, 1), '<Left>, which this course ignores', (d, c) => P.insertKey(d, c, '<Left>'), { lines: ['um'], cursor: at(0, 1) });
});

test('One character is typed, whatever it is; a named key is not', (t, P) => {
  check(t, P, ['ab'], at(0, 1), '<', (d, c) => P.insertKey(d, c, '<'), { lines: ['a<b'], cursor: at(0, 2) });
  check(t, P, ['ab'], at(0, 1), '>', (d, c) => P.insertKey(d, c, '>'), { lines: ['a>b'], cursor: at(0, 2) });
  check(t, P, ['ab'], at(0, 2), '{', (d, c) => P.insertKey(d, c, '{'), { lines: ['ab{'], cursor: at(0, 3) });
  for (const key of ['<Up>', '<End>', '<F5>', '<C-w>']) {
    check(t, P, ['ab'], at(0, 1), `${key}, which this course ignores`, (d, c) => P.insertKey(d, c, key), { lines: ['ab'], cursor: at(0, 1) });
  }
});

test('<CR> splits the line at the cursor', (t, P) => {
  check(t, P, ['umdois'], at(0, 2), '<CR>', (d, c) => P.insertKey(d, c, '<CR>'), { lines: ['um', 'dois'], cursor: at(1, 0) });
  check(t, P, ['um'], at(0, 2), '<CR>', (d, c) => P.insertKey(d, c, '<CR>'), { lines: ['um', ''], cursor: at(1, 0) });
});

test('<BS> deletes back, joining lines in column 0', (t, P) => {
  check(t, P, ['um'], at(0, 1), '<BS>', (d, c) => P.insertKey(d, c, '<BS>'), { lines: ['m'], cursor: at(0, 0) });
  check(t, P, ['um', 'dois'], at(1, 0), '<BS>', (d, c) => P.insertKey(d, c, '<BS>'), { lines: ['umdois'], cursor: at(0, 2) });
  check(t, P, ['um'], at(0, 0), '<BS>', (d, c) => P.insertKey(d, c, '<BS>'), { lines: ['um'], cursor: at(0, 0) });
});

test('<Esc> takes the cursor one step back', (t, P) => {
  check(t, P, ['umx'], at(0, 3), '<Esc>', (d, c) => P.leaveInsert(d, c), { cursor: at(0, 2) }, 'normal');
  check(t, P, ['um'], at(0, 0), '<Esc>', (d, c) => P.leaveInsert(d, c), { cursor: at(0, 0) }, 'normal');
});

test('Insert mode types like the one in Vim', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'insert'), words);
});
