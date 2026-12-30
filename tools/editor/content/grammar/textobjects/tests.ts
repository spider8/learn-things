// en: Text object tests. An object here is where it starts, where it ends, and its kind, like a motion.
// pt: Testes dos objetos de texto. Um objeto aqui é onde começa, onde termina, e o tipo, como um movimento.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

const at = (row: number, col: number): Pos => ({ row, col });

function object(t: TestContext, P: TestPieces, lines: string[], from: Pos, key: string, expected: { start: Pos; to: Pos; kind: Kind } | null, count = 1): void {
  const ed = openEditor(P, lines, from);
  t.expect(`${JSON.stringify(lines)} ${from.row},${from.col}: ${count > 1 ? count : ''}${key}`, () => {
    const o = P.textObject(ed.doc, from, key, count);
    if (!o || !o.ok) return null;
    const mine = { start: o.start, to: o.to, kind: o.kind };
    return expected && sameCharacters(mine, expected) ? expected : mine;
  }, expected);
}

// en: Inclusive up to a character and exclusive up to the next one take the same text: both answers are right.
// pt: Inclusivo até um caractere e exclusivo até o seguinte pegam o mesmo texto: as duas respostas estão certas.
function sameCharacters(a: { start: Pos; to: Pos; kind: Kind }, b: { start: Pos; to: Pos; kind: Kind }): boolean {
  const end = (o: { start: Pos; to: Pos; kind: Kind }): number | null =>
    o.kind === 'linewise' || before(o.to, o.start) ? null : o.to.col + (o.kind === 'inclusive' ? 1 : 0);
  return end(a) !== null && end(a) === end(b) && a.to.row === b.to.row && samePos(a.start, b.start);
}

test(T('iw is the word under the cursor, aw takes a blank with it', 'iw é a palavra sob o cursor, aw leva um branco junto'), (t, P) => {
  object(t, P, ['um dois tres'], at(0, 4), 'iw', { start: at(0, 3), to: at(0, 6), kind: 'inclusive' });
  object(t, P, ['um dois tres'], at(0, 4), 'aw', { start: at(0, 3), to: at(0, 7), kind: 'inclusive' });
  object(t, P, ['um  dois'], at(0, 2), 'iw', { start: at(0, 2), to: at(0, 3), kind: 'inclusive' });
  object(t, P, ['um  dois tres'], at(0, 2), 'aw', { start: at(0, 2), to: at(0, 7), kind: 'inclusive' });
  object(t, P, ['um dois tres'], at(0, 0), 'iw', { start: at(0, 0), to: at(0, 6), kind: 'inclusive' }, 3);
  object(t, P, ['um dois tres'], at(0, 0), 'aw', { start: at(0, 0), to: at(0, 7), kind: 'inclusive' }, 2);
});

test(T('aw at the end of a line takes the blanks before', 'aw no fim da linha pega os brancos de antes'), (t, P) => {
  object(t, P, ['um dois'], at(0, 4), 'aw', { start: at(0, 2), to: at(0, 6), kind: 'inclusive' });
  object(t, P, ['um dois.'], at(0, 4), 'aw', { start: at(0, 2), to: at(0, 6), kind: 'inclusive' });
  object(t, P, ['  um'], at(0, 2), 'aw', { start: at(0, 2), to: at(0, 3), kind: 'inclusive' });
  object(t, P, ['foo.bar'], at(0, 5), 'iW', { start: at(0, 0), to: at(0, 6), kind: 'inclusive' });
});

test(T('Quotes: the one before the cursor and the next', 'Aspas: a de antes do cursor e a seguinte'), (t, P) => {
  object(t, P, ['x = "um dois";'], at(0, 6), 'i"', { start: at(0, 5), to: at(0, 12), kind: 'exclusive' });
  object(t, P, ['x = "um dois";'], at(0, 6), 'a"', { start: at(0, 3), to: at(0, 12), kind: 'inclusive' });
  object(t, P, ['x = "um dois";'], at(0, 0), 'i"', { start: at(0, 5), to: at(0, 12), kind: 'exclusive' });
  object(t, P, ['"a" "b"'], at(0, 3), 'i"', { start: at(0, 3), to: at(0, 4), kind: 'exclusive' });
  object(t, P, ['x = "um" + "dois"'], at(0, 7), 'i"', { start: at(0, 5), to: at(0, 7), kind: 'exclusive' });
  object(t, P, ['say "a\\"b"'], at(0, 6), 'i"', { start: at(0, 5), to: at(0, 9), kind: 'exclusive' });
  object(t, P, ['say "a\\"b"'], at(0, 8), 'i"', { start: at(0, 5), to: at(0, 9), kind: 'exclusive' });
  object(t, P, ['x "um"  y'], at(0, 4), 'i"', { start: at(0, 2), to: at(0, 5), kind: 'inclusive' }, 2);
  object(t, P, ['sem aspas'], at(0, 0), 'i"', null);
  object(t, P, ['x "a\\\\" b "c"'], at(0, 8), 'i"', { start: at(0, 7), to: at(0, 10), kind: 'exclusive' });
  object(t, P, ['x "a"   b'], at(0, 3), 'a"', { start: at(0, 2), to: at(0, 7), kind: 'inclusive' });
});

test(T('Brackets nest', 'Os parênteses se aninham'), (t, P) => {
  object(t, P, ['f(a, (b), c)'], at(0, 6), 'i(', { start: at(0, 6), to: at(0, 6), kind: 'inclusive' });
  object(t, P, ['f(a, (b), c)'], at(0, 3), 'i(', { start: at(0, 2), to: at(0, 10), kind: 'inclusive' });
  object(t, P, ['f(a, (b), c)'], at(0, 3), 'a(', { start: at(0, 1), to: at(0, 11), kind: 'inclusive' });
  object(t, P, ['f(a, (b), c)'], at(0, 6), 'i(', { start: at(0, 2), to: at(0, 10), kind: 'inclusive' }, 2);
  object(t, P, ['if {', '  { a }', '}'], at(1, 0), 'i{', { start: at(1, 3), to: at(1, 5), kind: 'inclusive' });
  object(t, P, ['f()'], at(0, 0), 'i(', { start: at(0, 2), to: at(0, 2), kind: 'exclusive' });
  object(t, P, ['f()'], at(0, 1), 'i(', { start: at(0, 2), to: at(0, 2), kind: 'exclusive' });
  object(t, P, ['(x', '  (a)', ')'], at(1, 0), 'a(', { start: at(0, 0), to: at(2, 0), kind: 'inclusive' });
});

test(T('A closing bracket alone on its line stays out', 'Um parêntese de fechar sozinho na linha fica de fora'), (t, P) => {
  object(t, P, ['if {', '  x', '}'], at(1, 2), 'i{', { start: at(1, 0), to: at(2, 0), kind: 'exclusive' });
  object(t, P, ['if {', '  x', '}'], at(1, 2), 'a{', { start: at(0, 3), to: at(2, 0), kind: 'inclusive' });
  object(t, P, ['f(', '  a', ')'], at(1, 2), 'i(', { start: at(1, 0), to: at(2, 0), kind: 'exclusive' });
  object(t, P, ['if {', '  x', '  }'], at(1, 2), 'i{', { start: at(1, 0), to: at(2, 0), kind: 'exclusive' });
});

test(T('Outside any block, the next one counts', 'Fora de qualquer bloco, vale o próximo'), (t, P) => {
  object(t, P, ['a (b) c'], at(0, 0), 'i(', { start: at(0, 3), to: at(0, 3), kind: 'inclusive' });
  object(t, P, ['a [b] c'], at(0, 0), 'a[', { start: at(0, 2), to: at(0, 4), kind: 'inclusive' });
  object(t, P, ['abc'], at(0, 0), 'i(', null);
  object(t, P, ['x (a (b))'], at(0, 0), 'i(', { start: at(0, 6), to: at(0, 6), kind: 'inclusive' }, 2);
});

test(T('A paragraph is a run of lines with text', 'Um parágrafo é uma sequência de linhas com texto'), (t, P) => {
  const text = ['um', 'dois', '', 'tres'];
  object(t, P, text, at(0, 0), 'ip', { start: at(0, 0), to: at(1, 0), kind: 'linewise' });
  object(t, P, text, at(1, 1), 'ap', { start: at(0, 0), to: at(2, 0), kind: 'linewise' });
  object(t, P, text, at(2, 0), 'ip', { start: at(2, 0), to: at(2, 0), kind: 'linewise' });
  object(t, P, text, at(3, 0), 'ap', { start: at(2, 0), to: at(3, 0), kind: 'linewise' });
  object(t, P, ['um', '', 'dois', 'tres'], at(1, 0), 'ap', { start: at(1, 0), to: at(3, 0), kind: 'linewise' });
  object(t, P, ['', 'um', '', 'x'], at(0, 0), 'ap', { start: at(0, 0), to: at(1, 0), kind: 'linewise' });
  object(t, P, text, at(0, 0), 'ip', { start: at(0, 0), to: at(2, 0), kind: 'linewise' }, 2);
  object(t, P, text, at(0, 0), 'ap', null, 3);
});

test(T('Text objects take what they take in Vim', 'Os objetos de texto pegam o que pegam no Vim'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'objects'), words);
});
