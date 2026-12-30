// Testes do desfazer. As mudanças aqui são edições pequenas feitas à mão; os últimos testes rodam o editor inteiro.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'texto, cursor e registrador, como o Vim deixa',
  all: n => `${n} casos iguais aos do Vim`,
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

test('Um histórico novo não tem o que desfazer nem refazer', (t, P) => {
  const h = new P.History();
  t.expect('undo()', () => h.undo(), null);
  t.expect('as duas pilhas depois do undo', () => size(h), { done: 0, undone: 0 });
  t.expect('redo()', () => h.redo(), null);
  t.expect('as duas pilhas', () => size(h), { done: 0, undone: 0 });
  h.push(one);
  t.expect('undo(), depois de um push', () => h.undo(), one);
});

test('undo devolve a última mudança, e redo a devolve de novo', (t, P) => {
  const h = new P.History();
  h.push(one);
  t.expect('as duas pilhas depois do push', () => size(h), { done: 1, undone: 0 });
  t.expect('undo()', () => h.undo(), one);
  t.expect('as duas pilhas depois do undo', () => size(h), { done: 0, undone: 1 });
  t.expect('redo()', () => h.redo(), one);
  t.expect('as duas pilhas depois do redo', () => size(h), { done: 1, undone: 0 });
});

test('A última mudança é desfeita primeiro', (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.push(three);
  t.expect('undo()', () => h.undo(), three);
  t.expect('undo()', () => h.undo(), two);
  t.expect('undo()', () => h.undo(), one);
  t.expect('undo()', () => h.undo(), null);
});

test('redo anda para a frente na mesma ordem', (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.undo();
  h.undo();
  t.expect('redo()', () => h.redo(), one);
  t.expect('redo()', () => h.redo(), two);
  t.expect('redo()', () => h.redo(), null);
  t.expect('undo(), depois dos redos', () => h.undo(), two);
});

test('Uma mudança nova depois de desfazer apaga o que dava para refazer', (t, P) => {
  const h = new P.History();
  h.push(one);
  h.push(two);
  h.undo();
  h.push(three);
  t.expect('redo()', () => h.redo(), null);
  t.expect('as duas pilhas', () => size(h), { done: 2, undone: 0 });
  t.expect('undo()', () => h.undo(), three);
  h.undo();
  h.push(edit('um dois', 'um dois'));
  t.expect('redo(), depois do push de uma mudança que deixou o texto igual', () => h.redo(), null);
});

test('Um histórico longo guarda todas as mudanças', (t, P) => {
  const h = new P.History();
  const total = 1500;
  for (let i = 0; i < total; i++) h.push(edit(String(i), String(i + 1)));
  t.expect(`quantos undo() devolvem uma mudança depois de ${total} push()`, () => {
    let n = 0;
    while (n <= total && h.undo()) n++;
    return n;
  }, total);
});

test('Um comando é uma mudança', (t, P) => {
  const ed = openEditor(P, ['cor = verde'], { row: 0, col: 6 });
  t.do('cwazul<Esc>', () => ed.send('cwazul<Esc>'), () => screenOf(ed));
  t.expect('o texto', () => ed.lines(), ['cor = azul']);
  t.do('u', () => ed.send('u'), () => screenOf(ed));
  t.expect('o texto, de volta com um u', () => ed.lines(), ['cor = verde']);
  t.do('<C-r>', () => ed.send('<C-r>'), () => screenOf(ed));
  t.expect('o texto, de novo', () => ed.lines(), ['cor = azul']);
});

test('u e <C-r> fazem o que fazem no Vim', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'undo'), words);
});
