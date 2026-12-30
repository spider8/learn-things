// Testes da tela. A figura é a janela: o que a página pintaria.

const at = (row: number, col: number): Pos => ({ row, col });

function numbered(count: number): string[] {
  const lines: string[] = [];
  for (let i = 0; i < count; i++) lines.push('linha ' + i);
  return lines;
}

// Monta a tela uma vez, desenha, e devolve.
function layout(t: TestContext, P: TestPieces, lines: string[], view: any, cursor: Pos): any {
  const ed = openEditor(P, lines, cursor);
  let screen: any = null;
  // O passo diz que texto o doc tem; de um longo, bastam as pontas.
  const [first, last] = [lines[0], lines[lines.length - 1]].map(line => JSON.stringify(line));
  const text = lines.length > 3 ? `[${first}, …, ${last}]` : JSON.stringify(lines);
  t.do(`doc = ${text}; layoutScreen(doc, ${JSON.stringify(view)}, ${JSON.stringify(cursor)})`, () => {
    screen = P.layoutScreen(ed.doc, view, cursor);
  }, () => (screen && Array.isArray(screen.rows) && screen.cursor ? { lines: screen.rows, cursor: screen.cursor, mode: 'normal' } : null));
  return screen ?? {};
}

test('Uma tabulação vai até o próximo múltiplo de 4', (t, P) => {
  t.expect("screenColumn('ab', 1)", () => P.screenColumn('ab', 1), 1);
  t.expect("screenColumn('a\\tb', 2)", () => P.screenColumn('a\tb', 2), 4);
  t.expect("screenColumn('\\t\\tx', 2)", () => P.screenColumn('\t\tx', 2), 8);
  t.expect("screenColumn('abc\\tx', 4)", () => P.screenColumn('abc\tx', 4), 4);
  t.expect("screenColumn('abcd\\tx', 5)", () => P.screenColumn('abcd\tx', 5), 8);
  t.expect("screenColumn('ab', 2), depois do fim no modo Inserção", () => P.screenColumn('ab', 2), 2);
});

test('Linhas depois do fim aparecem como ~', (t, P) => {
  const screen = layout(t, P, ['um', 'dois'], { top: 0, left: 0, width: 10, height: 4 }, at(1, 2));
  t.expect('rows', () => screen.rows, ['um', 'dois', '~', '~']);
  t.expect('cursor', () => screen.cursor, at(1, 2));
  t.expect('view', () => screen.view, { top: 0, left: 0, width: 10, height: 4 });
});

test('Uma linha vazia fica vazia, e o ~ continua quando a janela anda de lado', (t, P) => {
  const screen = layout(t, P, ['um', '', 'dois'], { top: 0, left: 0, width: 10, height: 4 }, at(0, 0));
  t.expect('rows', () => screen.rows, ['um', '', 'dois', '~']);
  const aside = layout(t, P, ['abcdefgh', ''], { top: 0, left: 4, width: 4, height: 3 }, at(0, 5));
  t.expect('rows, com view.left 4', () => aside.rows, ['efgh', '', '~']);
});

test('A janela rola para baixo só o que o cursor precisa', (t, P) => {
  const screen = layout(t, P, numbered(10), { top: 0, left: 0, width: 10, height: 3 }, at(5, 0));
  t.expect('view.top', () => screen.view?.top, 3);
  t.expect('rows', () => screen.rows, ['linha 3', 'linha 4', 'linha 5']);
  t.expect('cursor', () => screen.cursor, at(2, 0));
  const next = layout(t, P, numbered(10), { top: 0, left: 0, width: 10, height: 3 }, at(3, 0));
  t.expect('view.top, uma linha depois da janela', () => next.view?.top, 1);
});

test('Um salto longo também para com o cursor na última linha', (t, P) => {
  const screen = layout(t, P, numbered(600), { top: 0, left: 0, width: 10, height: 10 }, at(500, 0));
  t.expect('view.top', () => screen.view?.top, 491);
  t.expect('cursor', () => screen.cursor, at(9, 0));
});

test('A janela rola para cima até o cursor', (t, P) => {
  const screen = layout(t, P, numbered(10), { top: 5, left: 0, width: 10, height: 3 }, at(2, 1));
  t.expect('view.top', () => screen.view?.top, 2);
  t.expect('cursor', () => screen.cursor, at(0, 1));
  const still = layout(t, P, numbered(10), { top: 2, left: 0, width: 10, height: 3 }, at(4, 0));
  t.expect('view.top, quando o cursor já cabe', () => still.view?.top, 2);
});

test('Uma linha longa rola de lado', (t, P) => {
  const screen = layout(t, P, ['abcdefghijklmnop', 'xy'], { top: 0, left: 0, width: 10, height: 2 }, at(0, 12));
  t.expect('view.left', () => screen.view?.left, 3);
  t.expect('rows', () => screen.rows, ['defghijklm', '']);
  t.expect('cursor', () => screen.cursor, at(0, 9));
  const next = layout(t, P, ['abcdefghijklmnop'], { top: 0, left: 0, width: 10, height: 1 }, at(0, 10));
  t.expect('view.left, uma coluna depois da janela', () => next.view?.left, 1);
  const back = layout(t, P, ['abcdefghijklmnop', 'xy'], { top: 0, left: 8, width: 10, height: 2 }, at(1, 1));
  t.expect('view.left, de volta ao cursor', () => back.view?.left, 1);
});

test('Rolar de lado conta colunas da tela', (t, P) => {
  const screen = layout(t, P, ['\t\tabcdefgh'], { top: 0, left: 0, width: 10, height: 1 }, at(0, 6));
  t.expect('view.left: o e está na coluna 12 da tela', () => screen.view?.left, 3);
  t.expect('rows', () => screen.rows, ['     abcde']);
  t.expect('cursor, no e', () => screen.cursor, at(0, 9));
});

test('Tabulações são espaços na tela', (t, P) => {
  const screen = layout(t, P, ['\tx', 'a\tb'], { top: 0, left: 0, width: 10, height: 2 }, at(0, 1));
  t.expect('rows', () => screen.rows, ['    x', 'a   b']);
  t.expect('cursor, no x', () => screen.cursor, at(0, 4));
});
