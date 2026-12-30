// en: Undo tests. Changes here are small hand-made edits; the last tests run the whole editor.
// pt: Testes do desfazer. As mudanças aqui são edições pequenas feitas à mão; os últimos testes rodam o editor inteiro.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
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

test(T('A new history has nothing to undo or redo', 'Um histórico novo não tem o que desfazer nem refazer'), (t, P) => {
  const h = new P.History();
  t.expect('undo()', () => h.undo(), null);
  t.expect(T('the two stacks after undo', 'as duas pilhas depois do undo'), () => size(h), { done: 0, undone: 0 });
  t.expect('redo()', () => h.redo(), null);
  t.expect(T('the two stacks', 'as duas pilhas'), () => size(h), { done: 0, undone: 0 });
  h.push(one);
  t.expect(T('undo(), after a push', 'undo(), depois de um push'), () => h.undo(), one);
});

test(T('undo gives back the last change, and redo gives it again', 'undo devolve a última mudança, e redo a devolve de novo'), (t, P) => {
  const h = new P.History();
  h.push(one);
  t.expect(T('the two stacks after push', 'as duas pilhas depois do push'), () => size(h), { done: 1, undone: 0 });
  t.expect('undo()', () => h.undo(), one);
  t.expect(T('the two stacks after undo', 'as duas pilhas depois do undo'), () => size(h), { done: 0, undone: 1 });
  t.expect('redo()', () => h.redo(), one);
  t.expect(T('the two stacks after redo', 'as duas pilhas depois do redo'), () => size(h), { done: 1, undone: 0 });
});

test(T('The last change is undone first', 'A última mudança é desfeita primeiro'), (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.push(three);
  t.expect('undo()', () => h.undo(), three);
  t.expect('undo()', () => h.undo(), two);
  t.expect('undo()', () => h.undo(), one);
  t.expect('undo()', () => h.undo(), null);
});

test(T('redo goes forward in the same order', 'redo anda para a frente na mesma ordem'), (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.undo();
  h.undo();
  t.expect('redo()', () => h.redo(), one);
  t.expect('redo()', () => h.redo(), two);
  t.expect('redo()', () => h.redo(), null);
  t.expect(T('undo(), after the redos', 'undo(), depois dos redos'), () => h.undo(), two);
});

test(T('A new change after an undo cannot be redone past', 'Uma mudança nova depois de desfazer apaga o que dava para refazer'), (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.undo();
  h.push(three);
  t.expect('redo()', () => h.redo(), null);
  t.expect(T('the two stacks', 'as duas pilhas'), () => size(h), { done: 2, undone: 0 });
  t.expect('undo()', () => h.undo(), three);
  h.undo();
  h.push(edit('um dois', 'um dois'));
  t.expect(T('redo(), after pushing a change that left the text as it was', 'redo(), depois do push de uma mudança que deixou o texto igual'), () => h.redo(), null);
});

test(T('A long history keeps every change', 'Um histórico longo guarda todas as mudanças'), (t, P) => {
  const h = new P.History();
  const total = 1500;
  for (let i = 0; i < total; i++) h.push(edit(String(i), String(i + 1)));
  t.expect(T(`how many undo() give a change back after ${total} push()`, `quantos undo() devolvem uma mudança depois de ${total} push()`), () => {
    let n = 0;
    while (n <= total && h.undo()) n++;
    return n;
  }, total);
});

test(T('One command is one change', 'Um comando é uma mudança'), (t, P) => {
  const ed = openEditor(P, ['cor = verde'], { row: 0, col: 6 });
  t.do('cwazul<Esc>', () => ed.send('cwazul<Esc>'), () => screenOf(ed));
  t.expect(T('the text', 'o texto'), () => ed.lines(), ['cor = azul']);
  t.do('u', () => ed.send('u'), () => screenOf(ed));
  t.expect(T('the text, back in one u', 'o texto, de volta com um u'), () => ed.lines(), ['cor = verde']);
  t.do('<C-r>', () => ed.send('<C-r>'), () => screenOf(ed));
  t.expect(T('the text, again', 'o texto, de novo'), () => ed.lines(), ['cor = azul']);
});

test(T('u and <C-r> do what they do in Vim', 'u e <C-r> fazem o que fazem no Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'undo'), words);
});
