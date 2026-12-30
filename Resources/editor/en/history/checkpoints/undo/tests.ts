// Undo tests. Changes here are small hand-made edits; the last tests run the whole editor.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

function edit(before: string, after: string): Edit {
  return { before, after, cursor: { row: 0, col: 0 } };
}

const one = edit('um', 'um dois');
const two = edit('um dois', 'um dois tres');
const three = edit('um dois tres', 'tres');

function size(h: any): unknown {
  return { done: h.done.length, undone: h.undone.length };
}

test('A new history has nothing to undo or redo', (t, P) => {
  const h = new P.History();
  t.expect('undo()', () => h.undo(), null);
  t.expect('the two stacks after undo', () => size(h), { done: 0, undone: 0 });
  t.expect('redo()', () => h.redo(), null);
  t.expect('the two stacks', () => size(h), { done: 0, undone: 0 });
  h.push(one);
  t.expect('undo(), after a push', () => h.undo(), one);
});

test('undo gives back the last change, and redo gives it again', (t, P) => {
  const h = new P.History();
  h.push(one);
  t.expect('the two stacks after push', () => size(h), { done: 1, undone: 0 });
  t.expect('undo()', () => h.undo(), one);
  t.expect('the two stacks after undo', () => size(h), { done: 0, undone: 1 });
  t.expect('redo()', () => h.redo(), one);
  t.expect('the two stacks after redo', () => size(h), { done: 1, undone: 0 });
});

test('The last change is undone first', (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.push(three);
  t.expect('undo()', () => h.undo(), three);
  t.expect('undo()', () => h.undo(), two);
  t.expect('undo()', () => h.undo(), one);
  t.expect('undo()', () => h.undo(), null);
});

test('redo goes forward in the same order', (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.undo();
  h.undo();
  t.expect('redo()', () => h.redo(), one);
  t.expect('redo()', () => h.redo(), two);
  t.expect('redo()', () => h.redo(), null);
  t.expect('undo(), after the redos', () => h.undo(), two);
});

test('A new change after an undo cannot be redone past', (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.undo();
  h.push(three);
  t.expect('redo()', () => h.redo(), null);
  t.expect('the two stacks', () => size(h), { done: 2, undone: 0 });
  t.expect('undo()', () => h.undo(), three);
  h.undo();
  h.push(edit('um dois', 'um dois'));
  t.expect('redo(), after pushing a change that left the text as it was', () => h.redo(), null);
});

test('A long history keeps every change', (t, P) => {
  const h = new P.History();
  const total = 1500;
  for (let i = 0; i < total; i++) h.push(edit(String(i), String(i + 1)));
  t.expect(`how many undo() give a change back after ${total} push()`, () => {
    let n = 0;
    while (n <= total && h.undo()) n++;
    return n;
  }, total);
});

test('One command is one change', (t, P) => {
  const ed = openEditor(P, ['cor = verde'], { row: 0, col: 6 });
  t.do('cwazul<Esc>', () => ed.send('cwazul<Esc>'), () => screenOf(ed));
  t.expect('the text', () => ed.lines(), ['cor = azul']);
  t.do('u', () => ed.send('u'), () => screenOf(ed));
  t.expect('the text, back in one u', () => ed.lines(), ['cor = verde']);
  t.do('<C-r>', () => ed.send('<C-r>'), () => screenOf(ed));
  t.expect('the text, again', () => ed.lines(), ['cor = azul']);
});

test('u and <C-r> do what they do in Vim', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'undo'), words);
});
