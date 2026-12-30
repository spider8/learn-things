// Screen tests. The picture is the window: what the page would paint.

const at = (row: number, col: number): Pos => ({ row, col });

function numbered(count: number): string[] {
  const lines: string[] = [];
  for (let i = 0; i < count; i++) lines.push('line ' + i);
  return lines;
}

// Lays out the screen once, pictures it, and gives it back.
function layout(t: TestContext, P: TestPieces, lines: string[], view: any, cursor: Pos): any {
  const ed = openEditor(P, lines, cursor);
  let screen: any = null;
  // The step says which text the doc has; of a long one, the ends are enough.
  const [first, last] = [lines[0], lines[lines.length - 1]].map(line => JSON.stringify(line));
  const text = lines.length > 3 ? `[${first}, …, ${last}]` : JSON.stringify(lines);
  t.do(`doc = ${text}; layoutScreen(doc, ${JSON.stringify(view)}, ${JSON.stringify(cursor)})`, () => {
    screen = P.layoutScreen(ed.doc, view, cursor);
  }, () => (screen && Array.isArray(screen.rows) && screen.cursor ? { lines: screen.rows, cursor: screen.cursor, mode: 'normal' } : null));
  return screen ?? {};
}

test('A tab reaches the next multiple of 4', (t, P) => {
  t.expect("screenColumn('ab', 1)", () => P.screenColumn('ab', 1), 1);
  t.expect("screenColumn('a\\tb', 2)", () => P.screenColumn('a\tb', 2), 4);
  t.expect("screenColumn('\\t\\tx', 2)", () => P.screenColumn('\t\tx', 2), 8);
  t.expect("screenColumn('abc\\tx', 4)", () => P.screenColumn('abc\tx', 4), 4);
  t.expect("screenColumn('abcd\\tx', 5)", () => P.screenColumn('abcd\tx', 5), 8);
  t.expect("screenColumn('ab', 2), past the end in Insert mode", () => P.screenColumn('ab', 2), 2);
});

test('Lines after the end show as ~', (t, P) => {
  const screen = layout(t, P, ['um', 'dois'], { top: 0, left: 0, width: 10, height: 4 }, at(1, 2));
  t.expect('rows', () => screen.rows, ['um', 'dois', '~', '~']);
  t.expect('cursor', () => screen.cursor, at(1, 2));
  t.expect('view', () => screen.view, { top: 0, left: 0, width: 10, height: 4 });
});

test('An empty line is empty, and ~ stays when the window goes sideways', (t, P) => {
  const screen = layout(t, P, ['um', '', 'dois'], { top: 0, left: 0, width: 10, height: 4 }, at(0, 0));
  t.expect('rows', () => screen.rows, ['um', '', 'dois', '~']);
  const aside = layout(t, P, ['abcdefgh', ''], { top: 0, left: 4, width: 4, height: 3 }, at(0, 5));
  t.expect('rows, with view.left 4', () => aside.rows, ['efgh', '', '~']);
});

test('The window scrolls down only as far as the cursor needs', (t, P) => {
  const screen = layout(t, P, numbered(10), { top: 0, left: 0, width: 10, height: 3 }, at(5, 0));
  t.expect('view.top', () => screen.view?.top, 3);
  t.expect('rows', () => screen.rows, ['line 3', 'line 4', 'line 5']);
  t.expect('cursor', () => screen.cursor, at(2, 0));
  const next = layout(t, P, numbered(10), { top: 0, left: 0, width: 10, height: 3 }, at(3, 0));
  t.expect('view.top, one line past the window', () => next.view?.top, 1);
});

test('A long jump also stops with the cursor on the last row', (t, P) => {
  const screen = layout(t, P, numbered(600), { top: 0, left: 0, width: 10, height: 10 }, at(500, 0));
  t.expect('view.top', () => screen.view?.top, 491);
  t.expect('cursor', () => screen.cursor, at(9, 0));
});

test('The window scrolls up to the cursor', (t, P) => {
  const screen = layout(t, P, numbered(10), { top: 5, left: 0, width: 10, height: 3 }, at(2, 1));
  t.expect('view.top', () => screen.view?.top, 2);
  t.expect('cursor', () => screen.cursor, at(0, 1));
  const still = layout(t, P, numbered(10), { top: 2, left: 0, width: 10, height: 3 }, at(4, 0));
  t.expect('view.top, when the cursor already fits', () => still.view?.top, 2);
});

test('A long line scrolls sideways', (t, P) => {
  const screen = layout(t, P, ['abcdefghijklmnop', 'xy'], { top: 0, left: 0, width: 10, height: 2 }, at(0, 12));
  t.expect('view.left', () => screen.view?.left, 3);
  t.expect('rows', () => screen.rows, ['defghijklm', '']);
  t.expect('cursor', () => screen.cursor, at(0, 9));
  const next = layout(t, P, ['abcdefghijklmnop'], { top: 0, left: 0, width: 10, height: 1 }, at(0, 10));
  t.expect('view.left, one column past the window', () => next.view?.left, 1);
  const back = layout(t, P, ['abcdefghijklmnop', 'xy'], { top: 0, left: 8, width: 10, height: 2 }, at(1, 1));
  t.expect('view.left, back to the cursor', () => back.view?.left, 1);
});

test('Scrolling sideways counts screen columns', (t, P) => {
  const screen = layout(t, P, ['\t\tabcdefgh'], { top: 0, left: 0, width: 10, height: 1 }, at(0, 6));
  t.expect('view.left: the e is in screen column 12', () => screen.view?.left, 3);
  t.expect('rows', () => screen.rows, ['     abcde']);
  t.expect('cursor, on the e', () => screen.cursor, at(0, 9));
});

test('Tabs are spaces on the screen', (t, P) => {
  const screen = layout(t, P, ['\tx', 'a\tb'], { top: 0, left: 0, width: 10, height: 2 }, at(0, 1));
  t.expect('rows', () => screen.rows, ['    x', 'a   b']);
  t.expect('cursor, on the x', () => screen.cursor, at(0, 4));
});
