// Line index tests. The text 'um\ndois\n\ntres' has lines starting at 0, 3, 8 and 9.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

const sample = 'um\ndois\n\ntres';

function startsAfter(P: TestPieces, action: (index: any) => void): number[] {
  const index = new P.LineIndex(sample);
  action(index);
  return index.starts;
}

test('Each newline starts a line', (t, P) => {
  t.expect("new LineIndex('um\\ndois\\n\\ntres').starts", () => new P.LineIndex(sample).starts, [0, 3, 8, 9]);
  t.expect("new LineIndex('').starts", () => new P.LineIndex('').starts, [0]);
  t.expect("new LineIndex('\\n').starts", () => new P.LineIndex('\n').starts, [0, 1]);
  t.expect('count', () => new P.LineIndex(sample).count, 4);
  t.expect('start(1)', () => new P.LineIndex(sample).start(1), 3);
});

test('rowOf finds the line of a position', (t, P) => {
  const index = new P.LineIndex(sample);
  t.expect('rowOf(0)', () => index.rowOf(0), 0);
  t.expect('rowOf(2), the newline of line 0', () => index.rowOf(2), 0);
  t.expect('rowOf(3), where line 1 starts', () => index.rowOf(3), 1);
  t.expect('rowOf(8), the empty line', () => index.rowOf(8), 2);
  t.expect('rowOf(13), the end of the text', () => index.rowOf(13), 3);
});

test('rowOf is a binary search', (t, P) => {
  const text = 'lines\n'.repeat(100000);
  const index = new P.LineIndex(text);
  // Counts every read of starts[i] from here on.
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
  t.do('20 calls of rowOf over 100,001 lines', () => {
    for (let i = 0; i < 20; i++) {
      reads = 0;
      rows.push(index.rowOf(i * 29989));
      most = Math.max(most, reads);
    }
  }, () => null);
  t.expect('rowOf(29989 × 7)', () => rows[7], Math.floor((7 * 29989) / 6));
  const limit = 'at most 40';
  t.expect('the most reads of starts in one call', () => (most <= 40 ? limit : String(most)), limit);
});

test('Inserting without a newline shifts the lines after', (t, P) => {
  t.expect("insert(1, 'XY')", () => startsAfter(P, i => i.insert(1, 'XY')), [0, 5, 10, 11]);
  t.expect("insert(13, '!'): nothing after it", () => startsAfter(P, i => i.insert(13, '!')), [0, 3, 8, 9]);
  t.expect("insert(3, '>'): line 1 starts at the same place", () => startsAfter(P, i => i.insert(3, '>')), [0, 3, 9, 10]);
});

test('Inserting newlines adds lines', (t, P) => {
  t.expect("insert(4, 'a\\nb\\n')", () => startsAfter(P, i => i.insert(4, 'a\nb\n')), [0, 3, 6, 8, 12, 13]);
  t.expect("insert(0, '\\n')", () => startsAfter(P, i => i.insert(0, '\n')), [0, 1, 4, 9, 10]);
  t.expect('count', () => {
    const index = new P.LineIndex('');
    index.insert(0, '\n\n\n');
    return index.count;
  }, 4);
});

test('Deleting newlines removes lines', (t, P) => {
  t.expect('delete(1, 4)', () => startsAfter(P, i => i.delete(1, 4)), [0, 5, 6]);
  t.expect('delete(2, 3), the first newline', () => startsAfter(P, i => i.delete(2, 3)), [0, 7, 8]);
  t.expect('delete(4, 6), inside a line', () => startsAfter(P, i => i.delete(4, 6)), [0, 3, 6, 7]);
  t.expect('delete(0, 13)', () => startsAfter(P, i => i.delete(0, 13)), [0]);
});

test('The editor runs on your index', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'insert' || c.group === 'cursor'), words, 'pieces');
});
