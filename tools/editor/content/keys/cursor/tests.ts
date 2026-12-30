// en: Cursor tests. A motion here is the answer of cursorMotion: where it goes and what kind of range it covers.
// pt: Testes do cursor. Um movimento aqui é a resposta de cursorMotion: aonde vai e que tipo de trecho cobre.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

type Moved = { to: Pos; kind: Kind } | null;

function motion(t: TestContext, P: TestPieces, lines: string[], at: Pos, key: string, count: number | null, expected: Moved, extra: { op?: string; want?: number } = {}): void {
  const ed = openEditor(P, lines, at);
  const want = extra.want ?? at.col;
  const label = `${JSON.stringify(lines)} ${at.row},${at.col}: ${count ?? ''}${extra.op ?? ''}${key}` + (extra.want !== undefined ? ` (want ${want})` : '');
  t.expect(label, () => {
    const m = P.cursorMotion(ed.doc, at, { key, count, want, op: extra.op ?? null, arg: null, last: null });
    return m ? { to: m.to, kind: m.kind } : null;
  }, expected);
}

const at = (row: number, col: number): Pos => ({ row, col });

test(T('h and l stay on the line', 'h e l ficam na linha'), (t, P) => {
  motion(t, P, ['abc'], at(0, 1), 'h', null, { to: at(0, 0), kind: 'exclusive' });
  motion(t, P, ['abc'], at(0, 1), 'l', null, { to: at(0, 2), kind: 'exclusive' });
  motion(t, P, ['abc'], at(0, 0), 'l', 5, { to: at(0, 2), kind: 'exclusive' });
  motion(t, P, ['abc'], at(0, 2), 'l', null, null);
  motion(t, P, ['abc'], at(0, 0), 'h', null, null);
});

test(T('With an operator, l reaches past the last character', 'Com um operador, l passa do último caractere'), (t, P) => {
  motion(t, P, ['abc'], at(0, 2), 'l', null, { to: at(0, 2), kind: 'inclusive' }, { op: 'd' });
  motion(t, P, ['abc'], at(0, 1), 'l', 3, { to: at(0, 2), kind: 'inclusive' }, { op: 'd' });
  motion(t, P, ['a'], at(0, 0), 'l', null, { to: at(0, 0), kind: 'inclusive' }, { op: 'd' });
  motion(t, P, ['abc'], at(0, 0), 'h', null, { to: at(0, 0), kind: 'exclusive' }, { op: 'd' });
});

test(T('j and k keep the wanted column', 'j e k guardam a coluna desejada'), (t, P) => {
  const lines = ['abcdef', 'ab', 'abcdef'];
  motion(t, P, lines, at(0, 4), 'j', null, { to: at(1, 1), kind: 'linewise' });
  motion(t, P, lines, at(1, 1), 'j', null, { to: at(2, 4), kind: 'linewise' }, { want: 4 });
  motion(t, P, lines, at(0, 4), 'j', 9, { to: at(2, 4), kind: 'linewise' });
  motion(t, P, lines, at(2, 0), 'j', null, null);
  motion(t, P, lines, at(0, 3), 'k', null, null);
  motion(t, P, ['abc', ''], at(0, 2), 'j', null, { to: at(1, 0), kind: 'linewise' });
});

test(T('A count does not move a cursor that is stuck', 'Uma contagem não faz andar um cursor preso'), (t, P) => {
  motion(t, P, ['um', 'dois'], at(1, 1), 'j', 3, null);
  motion(t, P, ['um', 'dois'], at(0, 1), 'k', 3, null);
  motion(t, P, ['um', 'dois'], at(1, 1), 'j', 3, null, { op: 'd' });
  motion(t, P, ['um', 'dois'], at(0, 1), 'k', 3, null, { op: 'd' });
  motion(t, P, ['abc'], at(0, 2), 'l', 3, null);
  motion(t, P, ['abc'], at(0, 0), 'h', 3, null);
});

test(T('The wanted column each motion leaves', 'A coluna desejada que cada movimento deixa'), (t, P) => {
  const lines = ['abcdef', 'ab', 'abcdef'];
  const want = (at: Pos, key: string, before: number): number | undefined =>
    P.cursorMotion(openEditor(P, lines, at).doc, at, { key, count: null, want: before, op: null, arg: null, last: null })?.want;
  t.expect(T("j through 'ab', wanting 4", "j passando por 'ab', querendo 4"), () => want(at(0, 4), 'j', 4), 4);
  t.expect(T('h from column 3, wanting 5', 'h da coluna 3, querendo 5'), () => want(at(0, 3), 'h', 5), 2);
  t.expect(T('$, the end of any line', '$, o fim de qualquer linha'), () => want(at(1, 0), '$', 0), Infinity);
  t.expect(T('l from column 0, wanting 5', 'l da coluna 0, querendo 5'), () => want(at(0, 0), 'l', 5), 1);
  t.expect(T('0 from column 3, wanting 5', '0 da coluna 3, querendo 5'), () => want(at(0, 3), '0', 5), 0);
});

test(T('^, gg and G make the first non-blank the wanted column', '^, gg e G fazem do primeiro não branco a coluna desejada'), (t, P) => {
  const lines = ['  abcdef', 'abcdefgh', '   abcde'];
  const go = (from: Pos, key: string, want: number): Motion | null =>
    P.cursorMotion(openEditor(P, lines, from).doc, from, { key, count: null, want, op: null, arg: null, last: null });
  const then = (from: Pos, first: string, second: string): Pos | undefined => {
    const m = go(from, first, from.col);
    return m ? go(m.to, second, m.want)?.to : undefined;
  };
  t.expect(T('^ on line 0, wanting 7: the new wanted column', '^ na linha 0, querendo 7: a nova coluna desejada'), () => go(at(0, 7), '^', 7)?.want, 2);
  t.expect(T('gg from 1,7, wanting 7: the new wanted column', 'gg de 1,7, querendo 7: a nova coluna desejada'), () => go(at(1, 7), 'gg', 7)?.want, 2);
  t.expect(T('gg and then j, from 1,7', 'gg e depois j, de 1,7'), () => then(at(1, 7), 'gg', 'j'), at(1, 2));
  t.expect(T('G and then k, from 1,7', 'G e depois k, de 1,7'), () => then(at(1, 7), 'G', 'k'), at(1, 3));
});

test(T('0, ^ and $ go along the line', '0, ^ e $ andam pela linha'), (t, P) => {
  motion(t, P, ['  um dois'], at(0, 5), '0', null, { to: at(0, 0), kind: 'exclusive' });
  motion(t, P, ['  um dois'], at(0, 5), '^', null, { to: at(0, 2), kind: 'exclusive' });
  motion(t, P, ['  um dois'], at(0, 0), '$', null, { to: at(0, 8), kind: 'inclusive' });
  motion(t, P, ['   '], at(0, 0), '^', null, { to: at(0, 2), kind: 'exclusive' });
  motion(t, P, [''], at(0, 0), '^', null, { to: at(0, 0), kind: 'exclusive' });
  motion(t, P, [''], at(0, 0), '$', null, { to: at(0, 0), kind: 'inclusive' });
  motion(t, P, ['um', 'dois'], at(0, 0), '$', 2, { to: at(1, 3), kind: 'inclusive' });
  motion(t, P, ['um', 'dois'], at(1, 0), '$', 2, null);
  motion(t, P, ['um', 'dois', 'cinco'], at(0, 0), '$', 2, { to: at(1, 3), kind: 'inclusive' });
  motion(t, P, ['um', 'dois', 'cinco'], at(0, 0), '$', 1, { to: at(0, 1), kind: 'inclusive' });
});

test(T('gg and G go to a line, at its first non-blank', 'gg e G vão para uma linha, no primeiro não branco'), (t, P) => {
  const lines = ['a', '  b', 'c'];
  motion(t, P, lines, at(0, 0), 'G', null, { to: at(2, 0), kind: 'linewise' });
  motion(t, P, lines, at(0, 0), 'G', 2, { to: at(1, 2), kind: 'linewise' });
  motion(t, P, lines, at(2, 0), 'G', 1, { to: at(0, 0), kind: 'linewise' });
  motion(t, P, lines, at(2, 0), 'gg', null, { to: at(0, 0), kind: 'linewise' });
  motion(t, P, lines, at(0, 0), 'gg', 9, { to: at(2, 0), kind: 'linewise' });
  motion(t, P, ['a', '   '], at(0, 0), 'G', null, { to: at(1, 2), kind: 'linewise' });
  motion(t, P, ['a', ''], at(0, 0), 'G', null, { to: at(1, 0), kind: 'linewise' });
});

test(T('The cursor moves like the one in Vim', 'O cursor anda como o do Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'cursor'), words);
});

test(T('Operators use your motions', 'Os operadores usam seus movimentos'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' && /^[0-9]*[dcy][0-9]*(j|k|G|gg|\$|0|\^|h|l)/.test(c.keys)), words);
});
