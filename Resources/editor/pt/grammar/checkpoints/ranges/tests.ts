// Testes dos trechos. Um movimento aqui é escrito à mão: aonde vai e o tipo dele.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'texto, cursor e registrador, como o Vim deixa',
  all: n => `${n} casos iguais aos do Vim`,
};

const at = (row: number, col: number): Pos => ({ row, col });

function range(t: TestContext, P: TestPieces, lines: string[], from: Pos, to: Pos, kind: Kind, op: string, expected: Range | null): void {
  const ed = openEditor(P, lines, from);
  const label = `${JSON.stringify(lines)}: ${op} ${'de'} ${from.row},${from.col} ${'até'} ${to.row},${to.col} ${kind}`;
  t.expect(label, () => P.operatorRange(ed.doc, from, { to, kind, want: to.col, ok: true }, op), expected);
}

test('Um trecho exclusivo deixa o fim de fora', (t, P) => {
  range(t, P, ['um dois'], at(0, 0), at(0, 3), 'exclusive', 'd', { kind: 'chars', start: at(0, 0), end: at(0, 3) });
  range(t, P, ['um dois'], at(0, 5), at(0, 3), 'exclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(0, 5) });
  range(t, P, ['um dois', 'tres'], at(1, 2), at(0, 3), 'exclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(1, 2) });
});

test('Um trecho inclusivo pega o último caractere', (t, P) => {
  range(t, P, ['um dois'], at(0, 0), at(0, 1), 'inclusive', 'd', { kind: 'chars', start: at(0, 0), end: at(0, 2) });
  range(t, P, ['um dois'], at(0, 3), at(0, 3), 'inclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(0, 4) });
  range(t, P, ['um dois'], at(0, 3), at(0, 6), 'inclusive', 'y', { kind: 'chars', start: at(0, 3), end: at(0, 7) });
  range(t, P, ['', 'um'], at(0, 0), at(0, 0), 'inclusive', 'd', { kind: 'chars', start: at(0, 0), end: at(0, 0) });
  range(t, P, ['um', ''], at(0, 1), at(1, 0), 'inclusive', 'y', { kind: 'chars', start: at(0, 1), end: at(1, 0) });
});

test('Um trecho por linha são linhas inteiras', (t, P) => {
  range(t, P, ['um', 'dois', 'tres'], at(0, 1), at(2, 0), 'linewise', 'd', { kind: 'lines', first: 0, last: 2, start: at(0, 1) });
  range(t, P, ['um', 'dois', 'tres'], at(2, 3), at(1, 0), 'linewise', 'y', { kind: 'lines', first: 1, last: 2, start: at(1, 0) });
});

test('Nada entre as pontas não é trecho', (t, P) => {
  range(t, P, ['um dois'], at(0, 2), at(0, 2), 'exclusive', 'd', null);
  range(t, P, ['um dois'], at(0, 0), at(0, 0), 'exclusive', 'c', null);
});

test('Um trecho exclusivo que termina na coluna 0 para na linha de cima', (t, P) => {
  range(t, P, ['um dois', 'tres'], at(0, 3), at(1, 0), 'exclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(0, 7) });
  range(t, P, ['um dois', 'tres'], at(0, 3), at(1, 0), 'exclusive', 'y', { kind: 'chars', start: at(0, 3), end: at(0, 7) });
  range(t, P, ['  um', 'tres'], at(0, 2), at(1, 0), 'exclusive', 'd', { kind: 'lines', first: 0, last: 0, start: at(0, 2) });
  range(t, P, ['  um', 'tres'], at(0, 2), at(1, 0), 'exclusive', 'c', { kind: 'lines', first: 0, last: 0, start: at(0, 2) });
  range(t, P, ['  um', 'tres'], at(0, 2), at(1, 0), 'exclusive', 'y', { kind: 'lines', first: 0, last: 0, start: at(0, 2) });
});

test('Um d em várias linhas do recuo até um fim pega as linhas inteiras', (t, P) => {
  range(t, P, ['  um', 'dois'], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
  range(t, P, ['  um', 'dois  '], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
  range(t, P, ['  um', 'dois x'], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
  range(t, P, ['  um', 'dois'], at(0, 3), at(1, 3), 'inclusive', 'd', { kind: 'chars', start: at(0, 3), end: at(1, 4) });
  range(t, P, ['  um', 'dois \t'], at(0, 2), at(1, 3), 'inclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
  range(t, P, ['  um', 'dois  '], at(0, 2), at(1, 4), 'exclusive', 'd', { kind: 'lines', first: 0, last: 1, start: at(0, 2) });
});

test('Essa regra é só do d: c e y ficam com os caracteres', (t, P) => {
  range(t, P, ['  um', 'dois'], at(0, 2), at(1, 3), 'inclusive', 'c', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
  range(t, P, ['  um', 'dois  '], at(0, 2), at(1, 3), 'inclusive', 'c', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
  range(t, P, ['  um', 'dois'], at(0, 2), at(1, 3), 'inclusive', 'y', { kind: 'chars', start: at(0, 2), end: at(1, 4) });
});

test('Os operadores cobrem o que o Vim cobre', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops'), words);
});
