// en: Line index tests. The text 'um\ndois\n\ntres' has lines starting at 0, 3, 8 and 9.
// pt: Testes do índice das linhas. O texto 'um\ndois\n\ntres' tem linhas começando em 0, 3, 8 e 9.

const words: VimWords = {
  keys: c => T(`${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`, `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`),
  result: T('text, cursor and register, as Vim leaves them', 'texto, cursor e registrador, como o Vim deixa'),
  all: n => T(`${n} cases match Vim`, `${n} casos iguais aos do Vim`),
};

const sample = 'um\ndois\n\ntres';

function startsAfter(P: TestPieces, action: (index: any) => void): number[] {
  const index = new P.LineIndex(sample);
  action(index);
  return index.starts;
}

test(T('Each newline starts a line', 'Cada quebra começa uma linha'), (t, P) => {
  t.expect("new LineIndex('um\\ndois\\n\\ntres').starts", () => new P.LineIndex(sample).starts, [0, 3, 8, 9]);
  t.expect("new LineIndex('').starts", () => new P.LineIndex('').starts, [0]);
  t.expect("new LineIndex('\\n').starts", () => new P.LineIndex('\n').starts, [0, 1]);
  t.expect('count', () => new P.LineIndex(sample).count, 4);
  t.expect('start(1)', () => new P.LineIndex(sample).start(1), 3);
});

test(T('rowOf finds the line of a position', 'rowOf acha a linha de uma posição'), (t, P) => {
  const index = new P.LineIndex(sample);
  t.expect('rowOf(0)', () => index.rowOf(0), 0);
  t.expect(T('rowOf(2), the newline of line 0', 'rowOf(2), a quebra da linha 0'), () => index.rowOf(2), 0);
  t.expect(T('rowOf(3), where line 1 starts', 'rowOf(3), onde a linha 1 começa'), () => index.rowOf(3), 1);
  t.expect(T('rowOf(8), the empty line', 'rowOf(8), a linha vazia'), () => index.rowOf(8), 2);
  t.expect(T('rowOf(13), the end of the text', 'rowOf(13), o fim do texto'), () => index.rowOf(13), 3);
});

test(T('rowOf is a binary search', 'rowOf é uma busca binária'), (t, P) => {
  const text = T('lines\n', 'linha\n').repeat(100000);
  const index = new P.LineIndex(text);
  // en: Counts every read of starts[i] from here on.
  // pt: Conta toda leitura de starts[i] daqui em diante.
  let reads = 0;
  const starts = index.starts;
  index.starts = new Proxy(starts, {
    get(target: number[], key: string | symbol) {
      if (typeof key === 'string' && /^\d+$/.test(key)) reads++;
      return (target as any)[key];
    },
  });
  let rows: number[] = [];
  let most = 0;
  t.do(T('20 calls of rowOf over 100,001 lines', '20 chamadas de rowOf em 100.001 linhas'), () => {
    for (let i = 0; i < 20; i++) {
      reads = 0;
      rows.push(index.rowOf(i * 29989));
      most = Math.max(most, reads);
    }
  }, () => null);
  t.expect('rowOf(29989 × 7)', () => rows[7], Math.floor((7 * 29989) / 6));
  const limit = T('at most 40', 'no máximo 40');
  t.expect(T('the most reads of starts in one call', 'o máximo de leituras de starts numa chamada'), () => (most <= 40 ? limit : String(most)), limit);
});

test(T('Inserting without a newline shifts the lines after', 'Inserir sem quebra empurra as linhas depois'), (t, P) => {
  t.expect("insert(1, 'XY')", () => startsAfter(P, i => i.insert(1, 'XY')), [0, 5, 10, 11]);
  t.expect(T("insert(13, '!'): nothing after it", "insert(13, '!'): nada depois"), () => startsAfter(P, i => i.insert(13, '!')), [0, 3, 8, 9]);
  t.expect(T("insert(3, '>'): line 1 starts at the same place", "insert(3, '>'): a linha 1 começa no mesmo lugar"), () => startsAfter(P, i => i.insert(3, '>')), [0, 3, 9, 10]);
});

test(T('Inserting newlines adds lines', 'Inserir quebras acrescenta linhas'), (t, P) => {
  t.expect("insert(4, 'a\\nb\\n')", () => startsAfter(P, i => i.insert(4, 'a\nb\n')), [0, 3, 6, 8, 12, 13]);
  t.expect("insert(0, '\\n')", () => startsAfter(P, i => i.insert(0, '\n')), [0, 1, 4, 9, 10]);
  t.expect('count', () => {
    const index = new P.LineIndex('');
    index.insert(0, '\n\n\n');
    return index.count;
  }, 4);
});

test(T('Deleting newlines removes lines', 'Apagar quebras remove linhas'), (t, P) => {
  t.expect('delete(1, 4)', () => startsAfter(P, i => i.delete(1, 4)), [0, 5, 6]);
  t.expect(T('delete(2, 3), the first newline', 'delete(2, 3), a primeira quebra'), () => startsAfter(P, i => i.delete(2, 3)), [0, 7, 8]);
  t.expect(T('delete(4, 6), inside a line', 'delete(4, 6), dentro de uma linha'), () => startsAfter(P, i => i.delete(4, 6)), [0, 3, 6, 7]);
  t.expect('delete(0, 13)', () => startsAfter(P, i => i.delete(0, 13)), [0]);
});

test(T('The editor runs on your index', 'O editor roda no seu índice'), (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'insert' || c.group === 'cursor'), words, 'pieces');
});
