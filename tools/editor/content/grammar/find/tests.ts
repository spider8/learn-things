// en: Tests of f, t, F, T, ; , and %. The picture shows where the cursor ends up.
// pt: Testes de f, t, F, T, ; , e %. A figura mostra onde o cursor termina.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

const at = (row: number, col: number): Pos => ({ row, col });

type Extra = { count?: number; arg?: string; last?: { key: string; ch: string } };

function find(t: TestContext, P: TestPieces, lines: string[], from: Pos, key: string, expected: { to: Pos; kind: Kind } | null, extra: Extra = {}): void {
  const ed = openEditor(P, lines, from);
  let m: Motion | null = null;
  const last = extra.last ? T(` (last search ${extra.last.key}${extra.last.ch})`, ` (última busca ${extra.last.key}${extra.last.ch})`) : '';
  t.do(`${JSON.stringify(lines)} ${from.row},${from.col}: ${extra.count ?? ''}${key}${extra.arg ?? ''}${last}`, () => {
    m = P.findMotion(ed.doc, from, { key, count: extra.count ?? null, want: from.col, op: null, arg: extra.arg ?? null, last: extra.last ?? null });
  }, () => ({ lines, cursor: m ? m.to : from, mode: 'normal' }));
  t.expect(T('where it goes, and the kind', 'aonde vai, e o tipo'), () => (m ? { to: m.to, kind: m.kind } : null), expected);
}

test(T('f and t search forward on the line', 'f e t procuram para a frente na linha'), (t, P) => {
  const line = ['um dois um'];
  find(t, P, line, at(0, 0), 'f', { to: at(0, 4), kind: 'inclusive' }, { arg: 'o' });
  find(t, P, line, at(0, 0), 't', { to: at(0, 3), kind: 'inclusive' }, { arg: 'o' });
  find(t, P, line, at(0, 0), 'f', { to: at(0, 7), kind: 'inclusive' }, { arg: ' ', count: 2 });
  find(t, P, line, at(0, 0), 'f', null, { arg: 'z' });
  find(t, P, line, at(0, 0), 'f', null, { arg: 'u', count: 2 });
});

test(T('F and T search backward', 'F e T procuram para trás'), (t, P) => {
  const line = ['um dois um'];
  find(t, P, line, at(0, 9), 'F', { to: at(0, 3), kind: 'exclusive' }, { arg: 'd' });
  find(t, P, line, at(0, 9), 'T', { to: at(0, 4), kind: 'exclusive' }, { arg: 'd' });
  find(t, P, line, at(0, 0), 'F', null, { arg: 'u' });
  find(t, P, line, at(0, 9), 'F', null, { arg: 'd', count: 2 });
});

test(T('; repeats the last search, and , reverses it', '; repete a última busca, e , a inverte'), (t, P) => {
  const line = ['um dois um'];
  find(t, P, line, at(0, 0), ';', { to: at(0, 4), kind: 'inclusive' }, { last: { key: 'f', ch: 'o' } });
  find(t, P, line, at(0, 9), ',', { to: at(0, 4), kind: 'exclusive' }, { last: { key: 'f', ch: 'o' } });
  find(t, P, line, at(0, 0), ';', null);
  find(t, P, line, at(0, 0), ';', { to: at(0, 7), kind: 'inclusive' }, { count: 2, last: { key: 'f', ch: ' ' } });
  find(t, P, line, at(0, 9), ',', { to: at(0, 2), kind: 'exclusive' }, { count: 2, last: { key: 'f', ch: ' ' } });
});

test(T('; after t does not stay put', '; depois de t não fica parado'), (t, P) => {
  find(t, P, ['a.b.c'], at(0, 0), ';', { to: at(0, 2), kind: 'inclusive' }, { last: { key: 't', ch: '.' } });
  find(t, P, ['a.b.c'], at(0, 4), ';', { to: at(0, 2), kind: 'exclusive' }, { last: { key: 'T', ch: '.' } });
  find(t, P, ['a.b.c.d'], at(0, 0), ';', { to: at(0, 2), kind: 'inclusive' }, { count: 2, last: { key: 't', ch: '.' } });
  find(t, P, ['a.b.c'], at(0, 0), ';', { to: at(0, 2), kind: 'inclusive' }, { count: 1, last: { key: 't', ch: '.' } });
  find(t, P, ['a.b.c'], at(0, 4), ',', { to: at(0, 2), kind: 'exclusive' }, { last: { key: 't', ch: '.' } });
});

test(T('% jumps to the matching bracket', '% pula para o par do parêntese'), (t, P) => {
  find(t, P, ['f(a, (b))'], at(0, 1), '%', { to: at(0, 8), kind: 'inclusive' });
  find(t, P, ['f(a, (b))'], at(0, 7), '%', { to: at(0, 5), kind: 'inclusive' });
  find(t, P, ['f(a, (b))'], at(0, 0), '%', { to: at(0, 8), kind: 'inclusive' });
  find(t, P, ['if {', '  x', '}'], at(0, 3), '%', { to: at(2, 0), kind: 'inclusive' });
  find(t, P, ['v[a[0]]'], at(0, 1), '%', { to: at(0, 6), kind: 'inclusive' });
  find(t, P, ['um (a)'], at(0, 0), '%', { to: at(0, 5), kind: 'inclusive' });
  find(t, P, ['abc'], at(0, 0), '%', null);
  find(t, P, ['abc', '(d)'], at(0, 0), '%', null);
  find(t, P, ['(a [b)'], at(0, 0), '%', { to: at(0, 5), kind: 'inclusive' });
  find(t, P, ['a < (b)'], at(0, 0), '%', { to: at(0, 6), kind: 'inclusive' });
});

test(T('A count before % is a percentage of the file', 'Uma contagem antes do % é uma porcentagem do arquivo'), (t, P) => {
  const lines = ['a', 'b', 'c', 'd', '  e', 'f', 'g', 'h', 'i', 'j'];
  find(t, P, lines, at(0, 0), '%', { to: at(4, 2), kind: 'linewise' }, { count: 50 });
  find(t, P, lines, at(0, 0), '%', { to: at(2, 0), kind: 'linewise' }, { count: 25 });
  find(t, P, lines, at(0, 0), '%', { to: at(9, 0), kind: 'linewise' }, { count: 100 });
  find(t, P, ['a', ''], at(0, 0), '%', { to: at(1, 0), kind: 'linewise' }, { count: 100 });
  find(t, P, lines, at(0, 0), '%', null, { count: 101 });
});

test(T('A search that finds its target answers ok: true', 'Uma busca que acha o alvo responde ok: true'), (t, P) => {
  const ok = (key: string, count: number | null, arg: string | null): boolean | undefined =>
    P.findMotion(openEditor(P, ['f(a)']).doc, at(0, 0), { key, count, want: 0, op: null, arg, last: null })?.ok;
  t.expect('fa', () => ok('f', null, 'a'), true);
  t.expect('%', () => ok('%', null, null), true);
  t.expect('100%', () => ok('%', 100, null), true);
});

test(T('The column where a search lands is the new wanted one', 'A coluna em que uma busca para é a nova coluna desejada'), (t, P) => {
  const want = (key: string, count: number | null, arg: string | null, last: { key: string; ch: string } | null = null): number | undefined =>
    P.findMotion(openEditor(P, ['x(ab)', '  c']).doc, at(0, 0), { key, count, want: 20, op: null, arg, last })?.want;
  t.expect(T('fa from column 0, wanting 20', 'fa da coluna 0, querendo 20'), () => want('f', null, 'a'), 2);
  t.expect(T('ta from column 0, wanting 20', 'ta da coluna 0, querendo 20'), () => want('t', null, 'a'), 1);
  t.expect(T('% from column 0, wanting 20', '% da coluna 0, querendo 20'), () => want('%', null, null), 4);
  t.expect(T('100% from column 0, wanting 20', '100% da coluna 0, querendo 20'), () => want('%', 100, null), 2);
});

test(T('f, t and % move like the ones in Vim', 'f, t e % andam como os do Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'find'), words);
});
