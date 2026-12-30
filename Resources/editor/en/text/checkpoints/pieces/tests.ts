// Piece table tests. The picture shows the two texts and the pieces that point into them.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor at ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'text, cursor and register, as Vim leaves them',
  all: n => `${n} cases match Vim`,
};

function inside(p: any): unknown {
  return p ? { original: p.original, added: p.added, pieces: p.pieces } : null;
}

function whole(p: any): string {
  return p.slice(0, p.length);
}

test('A new table is one piece of the original', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois')", () => { p = new P.PieceTable('um dois'); }, () => inside(p));
  t.expect('pieces', () => p.pieces, [{ source: 'original', start: 0, length: 7 }]);
  t.expect('length', () => p.length, 7);
  t.expect('slice(3, 7)', () => p.slice(3, 7), 'dois');
  t.expect("new PieceTable('').pieces: an empty file has no pieces", () => new P.PieceTable('').pieces, []);
  t.expect("new PieceTable('a').pieces", () => new P.PieceTable('a').pieces, [{ source: 'original', start: 0, length: 1 }]);
});

test('Inserting in the middle splits a piece in three', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois tres')", () => { p = new P.PieceTable('um dois tres'); }, () => inside(p));
  t.do("insert(2, ' e')", () => { try { p.insert(2, ' e'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('added', () => p.added, ' e');
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 2 },
    { source: 'added', start: 0, length: 2 },
    { source: 'original', start: 2, length: 10 },
  ]);
  t.expect('the text', () => whole(p), 'um e dois tres');
  t.expect('original, untouched', () => p.original, 'um dois tres');
});

test('Inserting at a piece boundary adds one piece', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('dois')", () => { p = new P.PieceTable('dois'); }, () => inside(p));
  t.do("insert(0, 'um ')", () => { try { p.insert(0, 'um '); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'added', start: 0, length: 3 },
    { source: 'original', start: 0, length: 4 },
  ]);
  t.do("insert(7, '!')", () => { try { p.insert(7, '!'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'added', start: 0, length: 3 },
    { source: 'original', start: 0, length: 4 },
    { source: 'added', start: 3, length: 1 },
  ]);
  t.expect('the text', () => whole(p), 'um dois!');
});

test('Typing in a row grows the last piece', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('ab')", () => { p = new P.PieceTable('ab'); }, () => inside(p));
  t.do("insert(1, 'x'); insert(2, 'y'); insert(3, 'z')", () => {
    try {
      p.insert(1, 'x');
      p.insert(2, 'y');
      p.insert(3, 'z');
    } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 1 },
    { source: 'added', start: 0, length: 3 },
    { source: 'original', start: 1, length: 1 },
  ]);
  t.expect('the text', () => whole(p), 'axyzb');
});

test('A word inserted right after the last one grows the piece too', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois tres'); insert(2, ' e')", () => {
    p = new P.PieceTable('um dois tres');
    try { p.insert(2, ' e'); } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.do("insert(4, ' mais')", () => { try { p.insert(4, ' mais'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 2 },
    { source: 'added', start: 0, length: 7 },
    { source: 'original', start: 2, length: 10 },
  ]);
  t.expect('the text', () => whole(p), 'um e mais dois tres');
});

test('Only the piece at the end of added grows', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('ab'); insert(1, 'x'); insert(0, 'y')", () => {
    p = new P.PieceTable('ab');
    try {
      p.insert(1, 'x');
      p.insert(0, 'y');
    } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.do("insert(3, 'z'): after the x, which is no longer the end of added", () => { try { p.insert(3, 'z'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'added', start: 1, length: 1 },
    { source: 'original', start: 0, length: 1 },
    { source: 'added', start: 0, length: 1 },
    { source: 'added', start: 2, length: 1 },
    { source: 'original', start: 1, length: 1 },
  ]);
  t.expect('the text', () => whole(p), 'yaxzb');
});

test('An empty insertion changes nothing', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('ab'); insert(1, '')", () => {
    p = new P.PieceTable('ab');
    try { p.insert(1, ''); } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.expect('pieces', () => p.pieces, [{ source: 'original', start: 0, length: 2 }]);
  t.expect('added', () => p.added, '');
});

test('delete keeps what is outside the range', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois tres'); insert(2, ' e')", () => {
    p = new P.PieceTable('um dois tres');
    try { p.insert(2, ' e'); } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.do('delete(0, 3)', () => { try { p.delete(0, 3); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'added', start: 1, length: 1 },
    { source: 'original', start: 2, length: 10 },
  ]);
  t.expect('the text', () => whole(p), 'e dois tres');
  t.expect('added keeps what was deleted', () => p.added, ' e');
});

test('delete inside one piece leaves two', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('abcdef')", () => { p = new P.PieceTable('abcdef'); }, () => inside(p));
  t.do('delete(2, 4)', () => { try { p.delete(2, 4); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 2 },
    { source: 'original', start: 4, length: 2 },
  ]);
  t.expect('length', () => p.length, 4);
  t.expect('slice(1, 3)', () => p.slice(1, 3), 'be');
});

test('delete leaves the pieces before the range as they are', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois tres'); insert(2, ' e')", () => {
    p = new P.PieceTable('um dois tres');
    try { p.insert(2, ' e'); } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.do('delete(9, 14)', () => { try { p.delete(9, 14); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 2 },
    { source: 'added', start: 0, length: 2 },
    { source: 'original', start: 2, length: 5 },
  ]);
  t.expect('the text', () => whole(p), 'um e dois');
});

test('A piece that is deleted whole leaves the list', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois tres'); insert(2, ' e')", () => {
    p = new P.PieceTable('um dois tres');
    try { p.insert(2, ' e'); } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.do('delete(2, 4)', () => { try { p.delete(2, 4); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 2 },
    { source: 'original', start: 2, length: 10 },
  ]);
  t.do('delete(0, 12)', () => { try { p.delete(0, 12); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, []);
  t.expect('length', () => p.length, 0);
  t.expect('added keeps what was typed, even with no piece on it', () => p.added, ' e');
});

test('The editor runs on your piece table', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'insert' || c.group === 'put'), words, 'pieces');
});
