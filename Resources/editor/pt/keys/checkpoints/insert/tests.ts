// Testes do modo Inserção. Cada passo mostra o texto e o cursor, como uma barra entre caracteres.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'texto, cursor e registrador, como o Vim deixa',
  all: n => `${n} casos iguais aos do Vim`,
};

const at = (row: number, col: number): Pos => ({ row, col });

// Roda uma peça num editor novo, desenha o texto e o cursor que ela devolveu, e confere os dois.
function check(t: TestContext, P: TestPieces, lines: string[], cursor: Pos, label: string, run: (doc: Doc, cursor: Pos) => Pos, expected: { lines?: string[]; cursor: Pos }, mode = 'insert'): void {
  const ed = openEditor(P, lines, cursor);
  let moved: Pos | null = null;
  t.do(`${JSON.stringify(lines)} ${cursor.row},${cursor.col}: ${label}`, () => {
    moved = run(ed.doc, cursor);
  }, () => ({ lines: ed.lines(), cursor: moved ?? cursor, mode }));
  if (expected.lines) t.expect('o texto', () => ed.lines(), expected.lines);
  t.expect('o cursor', () => moved, expected.cursor);
}

test('i, a, I e A escolhem onde a digitação começa', (t, P) => {
  const line = ['  um'];
  check(t, P, line, at(0, 2), 'i', (d, c) => P.startInsert(d, c, 'i'), { cursor: at(0, 2) });
  check(t, P, line, at(0, 2), 'a', (d, c) => P.startInsert(d, c, 'a'), { cursor: at(0, 3) });
  check(t, P, line, at(0, 3), 'I', (d, c) => P.startInsert(d, c, 'I'), { cursor: at(0, 2) });
  check(t, P, ['   '], at(0, 0), 'I', (d, c) => P.startInsert(d, c, 'I'), { cursor: at(0, 3) });
  check(t, P, line, at(0, 0), 'A', (d, c) => P.startInsert(d, c, 'A'), { cursor: at(0, 4) });
  check(t, P, [''], at(0, 0), 'a', (d, c) => P.startInsert(d, c, 'a'), { cursor: at(0, 0) });
});

test('o e O abrem uma linha', (t, P) => {
  check(t, P, ['um', 'dois'], at(0, 1), 'o', (d, c) => P.startInsert(d, c, 'o'), { lines: ['um', '', 'dois'], cursor: at(1, 0) });
  check(t, P, ['um', 'dois'], at(0, 1), 'O', (d, c) => P.startInsert(d, c, 'O'), { lines: ['', 'um', 'dois'], cursor: at(0, 0) });
  check(t, P, ['um'], at(0, 0), 'o', (d, c) => P.startInsert(d, c, 'o'), { lines: ['um', ''], cursor: at(1, 0) });
});

test('Um caractere digitado entra antes do cursor', (t, P) => {
  check(t, P, ['um'], at(0, 1), 'x', (d, c) => P.insertKey(d, c, 'x'), { lines: ['uxm'], cursor: at(0, 2) });
  check(t, P, ['um'], at(0, 2), 'ç', (d, c) => P.insertKey(d, c, 'ç'), { lines: ['umç'], cursor: at(0, 3) });
  check(t, P, ['um'], at(0, 0), '<Tab>', (d, c) => P.insertKey(d, c, '<Tab>'), { lines: ['\tum'], cursor: at(0, 1) });
  check(t, P, ['um'], at(0, 1), '<Del>, que este curso ignora', (d, c) => P.insertKey(d, c, '<Del>'), { lines: ['um'], cursor: at(0, 1) });
  check(t, P, ['um'], at(0, 1), '<Left>, que este curso ignora', (d, c) => P.insertKey(d, c, '<Left>'), { lines: ['um'], cursor: at(0, 1) });
});

test('Um caractere é digitado, seja qual for; uma tecla com nome, não', (t, P) => {
  check(t, P, ['ab'], at(0, 1), '<', (d, c) => P.insertKey(d, c, '<'), { lines: ['a<b'], cursor: at(0, 2) });
  check(t, P, ['ab'], at(0, 1), '>', (d, c) => P.insertKey(d, c, '>'), { lines: ['a>b'], cursor: at(0, 2) });
  check(t, P, ['ab'], at(0, 2), '{', (d, c) => P.insertKey(d, c, '{'), { lines: ['ab{'], cursor: at(0, 3) });
  for (const key of ['<Up>', '<End>', '<F5>', '<C-w>']) {
    check(t, P, ['ab'], at(0, 1), `${key}, que este curso ignora`, (d, c) => P.insertKey(d, c, key), { lines: ['ab'], cursor: at(0, 1) });
  }
});

test('<CR> divide a linha no cursor', (t, P) => {
  check(t, P, ['umdois'], at(0, 2), '<CR>', (d, c) => P.insertKey(d, c, '<CR>'), { lines: ['um', 'dois'], cursor: at(1, 0) });
  check(t, P, ['um'], at(0, 2), '<CR>', (d, c) => P.insertKey(d, c, '<CR>'), { lines: ['um', ''], cursor: at(1, 0) });
});

test('<BS> apaga para trás, juntando linhas na coluna 0', (t, P) => {
  check(t, P, ['um'], at(0, 1), '<BS>', (d, c) => P.insertKey(d, c, '<BS>'), { lines: ['m'], cursor: at(0, 0) });
  check(t, P, ['um', 'dois'], at(1, 0), '<BS>', (d, c) => P.insertKey(d, c, '<BS>'), { lines: ['umdois'], cursor: at(0, 2) });
  check(t, P, ['um'], at(0, 0), '<BS>', (d, c) => P.insertKey(d, c, '<BS>'), { lines: ['um'], cursor: at(0, 0) });
});

test('<Esc> leva o cursor um passo para trás', (t, P) => {
  check(t, P, ['umx'], at(0, 3), '<Esc>', (d, c) => P.leaveInsert(d, c), { cursor: at(0, 2) }, 'normal');
  check(t, P, ['um'], at(0, 0), '<Esc>', (d, c) => P.leaveInsert(d, c), { cursor: at(0, 0) }, 'normal');
});

test('O modo Inserção digita como o do Vim', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'insert'), words);
});
