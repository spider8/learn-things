// en: Word motion tests. The picture shows where the cursor ends up.
// pt: Testes dos movimentos de palavra. A figura mostra onde o cursor termina.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

const at = (row: number, col: number): Pos => ({ row, col });

// en: Runs one walk from a position and checks where the walker stopped and what it returned.
// pt: Roda uma caminhada a partir de uma posição e confere onde o walker parou e o que ela devolveu.
function walk(t: TestContext, P: TestPieces, lines: string[], from: Pos, call: string, run: (w: Walker) => boolean, to: Pos, ok: boolean): void {
  const ed = openEditor(P, lines, from);
  const w = new Walker(ed.doc, from);
  let result: unknown = null;
  t.do(`${JSON.stringify(lines)} ${from.row},${from.col}: ${call}`, () => {
    result = run(w);
  }, () => ({ lines, cursor: w.pos, mode: 'normal' }));
  t.expect(T('where the walker stopped, and the result', 'onde o walker parou, e o resultado'), () => ({ to: w.pos, ok: result }), { to, ok });
}

function motion(t: TestContext, P: TestPieces, lines: string[], from: Pos, key: string, expected: { to: Pos; kind: Kind } | null, extra: { count?: number; op?: string } = {}): void {
  const ed = openEditor(P, lines, from);
  let m: Motion | null = null;
  t.do(`${JSON.stringify(lines)} ${from.row},${from.col}: ${extra.count ?? ''}${extra.op ?? ''}${key}`, () => {
    m = P.wordMotion(ed.doc, from, { key, count: extra.count ?? null, want: from.col, op: extra.op ?? null, arg: null, last: null });
  }, () => ({ lines, cursor: m ? m.to : from, mode: 'normal' }));
  t.expect(T('where it goes, and the kind', 'aonde vai, e o tipo'), () => (m ? { to: m.to, kind: m.kind } : null), expected);
}

test(T('Three classes of characters', 'Três classes de caracteres'), (t, P) => {
  t.expect("charClass(' ', false)", () => P.charClass(' ', false), 0);
  t.expect("charClass('\\t', false)", () => P.charClass('\t', false), 0);
  t.expect(T("charClass('', false), the end of a line", "charClass('', false), o fim de uma linha"), () => P.charClass('', false), 0);
  t.expect("charClass('a', false)", () => P.charClass('a', false), 2);
  t.expect("charClass('_', false)", () => P.charClass('_', false), 2);
  t.expect("charClass('7', false)", () => P.charClass('7', false), 2);
  t.expect("charClass('ç', false)", () => P.charClass('ç', false), 2);
  t.expect("charClass('.', false)", () => P.charClass('.', false), 1);
  t.expect("charClass('(', false)", () => P.charClass('(', false), 1);
  t.expect(T("the class of each one of '09AZazÀ', the ends of the ranges", "a classe de cada um de '09AZazÀ', as pontas das faixas"), () => [...'09AZazÀ'].map(ch => P.charClass(ch, false)), [2, 2, 2, 2, 2, 2, 2]);
  t.expect(T("the class of each one of '/:@[`{', right outside them", "a classe de cada um de '/:@[`{', logo fora delas"), () => [...'/:@[`{'].map(ch => P.charClass(ch, false)), [1, 1, 1, 1, 1, 1]);
  t.expect("charClass('a', true)", () => P.charClass('a', true), 1);
  t.expect("charClass(' ', true)", () => P.charClass(' ', true), 0);
});

test(T('forwardWord goes to the start of the next word', 'forwardWord vai ao começo da próxima palavra'), (t, P) => {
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
  walk(t, P, ['um', ''], at(1, 0), T('forwardWord(w, 1, false, false), on the empty last line', 'forwardWord(w, 1, false, false), na última linha, vazia'), w => P.forwardWord(w, 1, false, false), at(1, 0), false);
  walk(t, P, ['um', '   ', 'dois'], at(0, 0), T('forwardWord(w, 1, false, false): a line of blanks is not empty', 'forwardWord(w, 1, false, false): uma linha de brancos não é vazia'), w => P.forwardWord(w, 1, false, false), at(2, 0), true);
});

test(T('backWord goes to the start of this word or the one before', 'backWord vai ao começo desta palavra ou da anterior'), (t, P) => {
  walk(t, P, ['um dois'], at(0, 5), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 3), true);
  walk(t, P, ['um dois'], at(0, 3), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), true);
  walk(t, P, ['foo.bar'], at(0, 5), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 4), true);
  walk(t, P, ['um', 'dois'], at(1, 0), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), true);
  walk(t, P, ['um', '', 'dois'], at(2, 0), 'backWord(w, 2, false)', w => P.backWord(w, 2, false), at(0, 0), true);
  walk(t, P, ['um', '', 'dois'], at(2, 0), T('backWord(w, 1, false): stops on the empty line', 'backWord(w, 1, false): para na linha vazia'), w => P.backWord(w, 1, false), at(1, 0), true);
  walk(t, P, ['  um'], at(0, 2), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), true);
  walk(t, P, ['um'], at(0, 0), 'backWord(w, 1, false)', w => P.backWord(w, 1, false), at(0, 0), false);
  walk(t, P, ['um', '   ', 'dois'], at(2, 0), T('backWord(w, 1, false): a line of blanks is not empty', 'backWord(w, 1, false): uma linha de brancos não é vazia'), w => P.backWord(w, 1, false), at(0, 0), true);
});

test(T('endWord goes to the end of this word or the next', 'endWord vai ao fim desta palavra ou da próxima'), (t, P) => {
  walk(t, P, ['um dois'], at(0, 0), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(0, 1), true);
  walk(t, P, ['um dois'], at(0, 1), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(0, 6), true);
  walk(t, P, ['um dois'], at(0, 1), T('endWord(w, 1, false, true, false), stop: stays', 'endWord(w, 1, false, true, false), stop: fica'), w => P.endWord(w, 1, false, true, false), at(0, 1), true);
  walk(t, P, ['um', 'dois'], at(0, 1), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(1, 3), true);
  walk(t, P, ['um', '', 'dois'], at(0, 1), 'endWord(w, 1, false, false, false)', w => P.endWord(w, 1, false, false, false), at(2, 3), true);
  walk(t, P, ['um', '', 'dois'], at(0, 1), T('endWord(w, 1, false, false, true), empty: stops on the empty line', 'endWord(w, 1, false, false, true), empty: para na linha vazia'), w => P.endWord(w, 1, false, false, true), at(1, 0), true);
  walk(t, P, ['um', ' dois'], at(0, 1), T('endWord(w, 1, false, false, true), empty: a line that starts with a blank is not empty', 'endWord(w, 1, false, false, true), empty: uma linha que começa com branco não é vazia'), w => P.endWord(w, 1, false, false, true), at(1, 4), true);
  walk(t, P, ['um', ''], at(1, 0), T('endWord(w, 1, false, false, false), on the empty last line', 'endWord(w, 1, false, false, false), na última linha, vazia'), w => P.endWord(w, 1, false, false, false), at(1, 0), false);
});

test(T('backEndWord goes to the end of the word before', 'backEndWord vai ao fim da palavra anterior'), (t, P) => {
  walk(t, P, ['um dois'], at(0, 5), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(0, 1), true);
  walk(t, P, ['um', 'dois'], at(1, 2), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(0, 1), true);
  walk(t, P, ['foo.bar'], at(0, 5), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(0, 3), true);
  walk(t, P, ['um', '', '  dois'], at(2, 3), 'backEndWord(w, 1, false)', w => P.backEndWord(w, 1, false), at(1, 0), true);
});

test(T('wordMotion turns the walks into motions', 'wordMotion transforma as caminhadas em movimentos'), (t, P) => {
  motion(t, P, ['um dois tres'], at(0, 0), 'w', { to: at(0, 3), kind: 'exclusive' });
  motion(t, P, ['um dois tres'], at(0, 0), 'e', { to: at(0, 1), kind: 'inclusive' });
  motion(t, P, ['um dois tres'], at(0, 9), 'b', { to: at(0, 8), kind: 'exclusive' });
  motion(t, P, ['um dois tres'], at(0, 9), 'ge', { to: at(0, 6), kind: 'inclusive' });
  motion(t, P, ['um dois tres'], at(0, 0), 'w', { to: at(0, 8), kind: 'exclusive' }, { count: 2 });
  motion(t, P, ['foo.bar x'], at(0, 8), 'gE', { to: at(0, 6), kind: 'inclusive' });
  motion(t, P, ['um.dois'], at(0, 5), 'gE', { to: at(0, 0), kind: 'inclusive' });
  motion(t, P, ['um dois'], at(0, 3), 'w', { to: at(0, 6), kind: 'inclusive' });
});

test(T('ok says whether the motion had where to go', 'ok diz se o movimento tinha para onde ir'), (t, P) => {
  const ok = (key: string, col: number, op: string | null): boolean | undefined =>
    P.wordMotion(openEditor(P, ['um dois'], at(0, col)).doc, at(0, col), { key, count: null, want: col, op, arg: null, last: null })?.ok;
  t.expect(T('w on the last character of the text', 'w no último caractere do texto'), () => ok('w', 6, null), false);
  t.expect(T('dw in the same place', 'dw no mesmo lugar'), () => ok('w', 6, 'd'), true);
  t.expect(T('e on the last character of the text', 'e no último caractere do texto'), () => ok('e', 6, null), false);
  t.expect(T('w on the first word', 'w na primeira palavra'), () => ok('w', 0, null), true);
  t.expect(T('b in column 0', 'b na coluna 0'), () => ok('b', 0, null), false);
  t.expect(T('db in column 0', 'db na coluna 0'), () => ok('b', 0, 'd'), false);
});

test(T('The column where a motion lands is the new wanted one', 'A coluna em que um movimento para é a nova coluna desejada'), (t, P) => {
  const want = (key: string, col: number): number | undefined =>
    P.wordMotion(openEditor(P, ['um dois tres']).doc, at(0, col), { key, count: null, want: 20, op: null, arg: null, last: null })?.want;
  t.expect(T('w from column 0, wanting 20', 'w da coluna 0, querendo 20'), () => want('w', 0), 3);
  t.expect(T('e from column 0, wanting 20', 'e da coluna 0, querendo 20'), () => want('e', 0), 1);
  t.expect(T('b from column 9, wanting 20', 'b da coluna 9, querendo 20'), () => want('b', 9), 8);
  t.expect(T('ge from column 9, wanting 20', 'ge da coluna 9, querendo 20'), () => want('ge', 9), 6);
});

test(T('cw is ce, and dw stops at the end of the line', 'cw é ce, e dw para no fim da linha'), (t, P) => {
  motion(t, P, ['um dois'], at(0, 0), 'w', { to: at(0, 1), kind: 'inclusive' }, { op: 'c' });
  motion(t, P, ['um dois'], at(0, 1), 'w', { to: at(0, 1), kind: 'inclusive' }, { op: 'c' });
  motion(t, P, ['um dois', 'tres'], at(0, 3), 'w', { to: at(0, 6), kind: 'inclusive' }, { op: 'd' });
  motion(t, P, ['um  dois'], at(0, 2), 'w', { to: at(0, 4), kind: 'exclusive' }, { op: 'c' });
});

test(T('Word motions move like the ones in Vim', 'Os movimentos de palavra andam como os do Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'words'), words);
});

test(T('Operators with word motions do what Vim does', 'Operadores com movimentos de palavra fazem o que o Vim faz'), (t, P) => {
  checkVim(t, P, vimCases(c => /^[0-9]*[dcy][0-9]*(w|W|b|B|e|E|ge|gE)/.test(c.keys)), words);
});
