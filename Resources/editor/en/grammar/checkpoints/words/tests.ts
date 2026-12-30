// Word motion tests. The picture shows where the cursor ends up.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

const at = (row: number, col: number): Pos => ({ row, col });

// Runs one walk from a position and checks where the walker stopped and what it returned.
function walk(t: TestContext, P: TestPieces, lines: string[], from: Pos, call: string, run: (w: Walker) => boolean, to: Pos, ok: boolean): void {
  const ed = openEditor(P, lines, from);
  const w = new Walker(ed.doc, from);
  let result: unknown = null;
  t.do(`${JSON.stringify(lines)} ${from.row},${from.col}: ${call}`, () => {
    result = run(w);
  }, () => ({ lines, cursor: w.pos, mode: 'normal' }));
  t.expect('where the walker stopped, and the result', () => ({ to: w.pos, ok: result }), { to, ok });
}

function motion(t: TestContext, P: TestPieces, lines: string[], from: Pos, key: string, expected: { to: Pos; kind: Kind } | null, extra: { count?: number; op?: string } = {}): void {
  const ed = openEditor(P, lines, from);
  let m: Motion | null = null;
  t.do(`${JSON.stringify(lines)} ${from.row},${from.col}: ${extra.count ?? ''}${extra.op ?? ''}${key}`, () => {
    m = P.wordMotion(ed.doc, from, { key, count: extra.count ?? null, want: from.col, op: extra.op ?? null, arg: null, last: null });
  }, () => ({ lines, cursor: m ? m.to : from, mode: 'normal' }));
  t.expect('where it goes, and the kind', () => (m ? { to: m.to, kind: m.kind } : null), expected);
}

test('Three classes of characters', (t, P) => {
  t.expect("charClass(' ', false)", () => P.charClass(' ', false), 0);
  t.expect("charClass('\\t', false)", () => P.charClass('\t', false), 0);
  t.expect("charClass('', false), the end of a line", () => P.charClass('', false), 0);
  t.expect("charClass('a', false)", () => P.charClass('a', false), 2);
  t.expect("charClass('_', false)", () => P.charClass('_', false), 2);
  t.expect("charClass('7', false)", () => P.charClass('7', false), 2);
  t.expect("charClass('ç', false)", () => P.charClass('ç', false), 2);
  t.expect("charClass('.', false)", () => P.charClass('.', false), 1);
  t.expect("charClass('(', false)", () => P.charClass('(', false), 1);
  t.expect("the class of each one of '09AZazÀ', the ends of the ranges", () => [...'09AZazÀ'].map(ch => P.charClass(ch, false)), [2, 2, 2, 2, 2, 2, 2]);
  t.expect("the class of each one of '/:@[`{', right outside them", () => [...'/:@[`{'].map(ch => P.charClass(ch, false)), [1, 1, 1, 1, 1, 1]);
  t.expect("charClass('a', true)", () => P.charClass('a', true), 1);
  t.expect("charClass(' ', true)", () => P.charClass(' ', true), 0);
});

test('forwardWord goes to the start of the next word', (t, P) => {
  walk(t, P, ['um dois'], at(0, 0), 'forwardWord(w, 1, false, false)', w => P.forwardWord(w, 1, false, false), at(0, 3), true);
  walk(t, P, ['foo.bar'], at(0, 0), 'forwardWord(w, 1, false, false)', w => P.forwardWord(w, 1, false, false), at(0, 3), true);
  walk(t, P, ['foo.bar baz'], at(0, 0), 'forwardWord(w, 1, true, false)', w => P.forwardWord(w, 1, true, false), at(0, 8), true);
  walk(t, P, ['um', 'dois'], at(0, 0), 'forwardWord(w, 1, false, false)', w => P.forwardWord(w, 1, false, false), at(1, 0), true);
  walk(t, P, ['um', '', 'dois'], at(0, 0), 'forwardWord(w, 2, false, false)', w => P.forwardWord(w, 2, false, false), at(2, 0), true);
  walk(t, P, ['um dois', 'tres'], at(0, 3), 'forwardWord(w, 1, false, true)', w => P.forwardWord(w, 1, false, true), at(0, 7), true);
  walk(t, P, ['um'], at(0, 0), 'forwardWord(w, 1, false, false)', w => P.forwardWord(w, 1, false, false), at(0, 2), true);
  walk(t, P, ['um'], at(0, 1), 'forwardWord(w, 1, false, false)', w => P.forwardWord(w, 1, false, false), at(0, 2), false);
  walk(t, P, ['um'], at(0, 1), 'forwardWord(w, 1, false, true)', w => P.forwardWord(w, 1, false, true), at(0, 2), false);
  walk(t, P, ['um', 'dois'], at(0, 1), 'forwardWord(w, 1, false, true)', w => P.forwardWord(w, 1, false, true), at(0, 2), true);
  walk(t, P, ['um', ''], at(1, 0), 'forwardWord(w, 1, false, false), on the empty last line', w => P.forwardWord(w, 1, false, false), at(1, 0), false);
  walk(t, P, ['um', '   ', 'dois'], at(0, 0), 'forwardWord(w, 1, false, false): a line of blanks is not empty', w => P.forwardWord(w, 1, false, false), at(2, 0), true);
});

test('backWord goes to the start of this word or the one before', (t, P) => {
  walk(t, P, ['um dois'], at(0, 5), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 3), true);
  walk(t, P, ['um dois'], at(0, 3), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), true);
  walk(t, P, ['foo.bar'], at(0, 5), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 4), true);
  walk(t, P, ['um', 'dois'], at(1, 0), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), true);
  walk(t, P, ['um', '', 'dois'], at(2, 0), 'backWord(w, 2, false)', w => P.backWord(w, 2, false), at(0, 0), true);
  walk(t, P, ['um', '', 'dois'], at(2, 0), 'backWord(w, 1, false): stops on the empty line', w => P.backWord(w, 1, false), at(1, 0), true);
  walk(t, P, ['  um'], at(0, 2), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), true);
  walk(t, P, ['um'], at(0, 0), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), false);
  walk(t, P, ['um', '   ', 'dois'], at(2, 0), 'backWord(w, 1, false): a line of blanks is not empty', w => P.backWord(w, 1, false), at(0, 0), true);
});

test('endWord goes to the end of this word or the next', (t, P) => {
  walk(t, P, ['um dois'], at(0, 0), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(0, 1), true);
  walk(t, P, ['um dois'], at(0, 1), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(0, 6), true);
  walk(t, P, ['um dois'], at(0, 1), 'endWord(w, 1, false, true, false), stop: stays', w => P.endWord(w, 1, false, true, false), at(0, 1), true);
  walk(t, P, ['um', 'dois'], at(0, 1), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(1, 3), true);
  walk(t, P, ['um', '', 'dois'], at(0, 1), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(2, 3), true);
  walk(t, P, ['um', '', 'dois'], at(0, 1), 'endWord(w, 1, false, false, true), empty: stops on the empty line', w => P.endWord(w, 1, false, false, true), at(1, 0), true);
  walk(t, P, ['um', ' dois'], at(0, 1), 'endWord(w, 1, false, false, true), empty: a line that starts with a blank is not empty', w => P.endWord(w, 1, false, false, true), at(1, 4), true);
  walk(t, P, ['um', ''], at(1, 0), 'endWord(w, 1, false, false, false), on the empty last line', w => P.endWord(w, 1, false, false, false), at(1, 0), false);
});

test('backEndWord goes to the end of the word before', (t, P) => {
  walk(t, P, ['um dois'], at(0, 5), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(0, 1), true);
  walk(t, P, ['um', 'dois'], at(1, 2), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(0, 1), true);
  walk(t, P, ['foo.bar'], at(0, 5), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(0, 3), true);
  walk(t, P, ['um', '', '  dois'], at(2, 3), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(1, 0), true);
});

test('wordMotion turns the walks into motions', (t, P) => {
  motion(t, P, ['um dois tres'], at(0, 0), 'w', { to: at(0, 3), kind: 'exclusive' });
  motion(t, P, ['um dois tres'], at(0, 0), 'e', { to: at(0, 1), kind: 'inclusive' });
  motion(t, P, ['um dois tres'], at(0, 9), 'b', { to: at(0, 8), kind: 'exclusive' });
  motion(t, P, ['um dois tres'], at(0, 9), 'ge', { to: at(0, 6), kind: 'inclusive' });
  motion(t, P, ['um dois tres'], at(0, 0), 'w', { to: at(0, 8), kind: 'exclusive' }, { count: 2 });
  motion(t, P, ['foo.bar x'], at(0, 8), 'gE', { to: at(0, 6), kind: 'inclusive' });
  motion(t, P, ['um.dois'], at(0, 5), 'gE', { to: at(0, 0), kind: 'inclusive' });
  motion(t, P, ['um dois'], at(0, 3), 'w', { to: at(0, 6), kind: 'inclusive' });
});

test('ok says whether the motion had where to go', (t, P) => {
  const ok = (key: string, col: number, op: string | null): boolean | undefined =>
    P.wordMotion(openEditor(P, ['um dois'], at(0, col)).doc, at(0, col), { key, count: null, want: col, op, arg: null, last: null })?.ok;
  t.expect('w on the last character of the text', () => ok('w', 6, null), false);
  t.expect('dw in the same place', () => ok('w', 6, 'd'), true);
  t.expect('e on the last character of the text', () => ok('e', 6, null), false);
  t.expect('w on the first word', () => ok('w', 0, null), true);
  t.expect('b in column 0', () => ok('b', 0, null), false);
  t.expect('db in column 0', () => ok('b', 0, 'd'), false);
});

test('The column where a motion lands is the new wanted one', (t, P) => {
  const want = (key: string, col: number): number | undefined =>
    P.wordMotion(openEditor(P, ['um dois tres']).doc, at(0, col), { key, count: null, want: 20, op: null, arg: null, last: null })?.want;
  t.expect('w from column 0, wanting 20', () => want('w', 0), 3);
  t.expect('e from column 0, wanting 20', () => want('e', 0), 1);
  t.expect('b from column 9, wanting 20', () => want('b', 9), 8);
  t.expect('ge from column 9, wanting 20', () => want('ge', 9), 6);
});

test('cw is ce, and dw stops at the end of the line', (t, P) => {
  motion(t, P, ['um dois'], at(0, 0), 'w', { to: at(0, 1), kind: 'inclusive' }, { op: 'c' });
  motion(t, P, ['um dois'], at(0, 1), 'w', { to: at(0, 1), kind: 'inclusive' }, { op: 'c' });
  motion(t, P, ['um dois', 'tres'], at(0, 3), 'w', { to: at(0, 6), kind: 'inclusive' }, { op: 'd' });
  motion(t, P, ['um  dois'], at(0, 2), 'w', { to: at(0, 4), kind: 'exclusive' }, { op: 'c' });
});

test('Word motions move like the ones in Vim', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'words'), words);
});

test('Operators with word motions do what Vim does', (t, P) => {
  checkVim(t, P, vimCases(c => /^[0-9]*[dcy][0-9]*(w|W|b|B|e|E|ge|gE)/.test(c.keys)), words);
});
