// Testes da piece table. A figura mostra os dois textos e os pedaços que apontam para eles.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'texto, cursor e registrador, como o Vim deixa',
  all: n => `${n} casos iguais aos do Vim`,
};

function inside(p: any): unknown {
  return p ? { original: p.original, added: p.added, pieces: p.pieces } : null;
}

function whole(p: any): string {
  return p.slice(0, p.length);
}

test('Uma tabela nova é um pedaço do original', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois')", () => { p = new P.PieceTable('um dois'); }, () => inside(p));
  t.expect('pieces', () => p.pieces, [{ source: 'original', start: 0, length: 7 }]);
  t.expect('length', () => p.length, 7);
  t.expect('slice(3, 7)', () => p.slice(3, 7), 'dois');
  t.expect("new PieceTable('').pieces: um arquivo vazio não tem pedaços", () => new P.PieceTable('').pieces, []);
  t.expect("new PieceTable('a').pieces", () => new P.PieceTable('a').pieces, [{ source: 'original', start: 0, length: 1 }]);
});

test('Inserir no meio divide um pedaço em três', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('um dois tres')", () => { p = new P.PieceTable('um dois tres'); }, () => inside(p));
  t.do("insert(2, ' e')", () => { try { p.insert(2, ' e'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('added', () => p.added, ' e');
  t.expect('pieces', () => p.pieces, [
    { source: 'original', start: 0, length: 2 },
    { source: 'added', start: 0, length: 2 },
    { source: 'original', start: 2, length: 10 },
  ]);
  t.expect('o texto', () => whole(p), 'um e dois tres');
  t.expect('original, intocado', () => p.original, 'um dois tres');
});

test('Inserir na divisa entre pedaços acrescenta um pedaço', (t, P) => {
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
  t.expect('o texto', () => whole(p), 'um dois!');
});

test('Digitar em sequência aumenta o último pedaço', (t, P) => {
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
  t.expect('o texto', () => whole(p), 'axyzb');
});

test('Uma palavra inserida logo depois da última também aumenta o pedaço', (t, P) => {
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
  t.expect('o texto', () => whole(p), 'um e mais dois tres');
});

test('Só o pedaço do fim de added cresce', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('ab'); insert(1, 'x'); insert(0, 'y')", () => {
    p = new P.PieceTable('ab');
    try {
      p.insert(1, 'x');
      p.insert(0, 'y');
    } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.do("insert(3, 'z'): depois do x, que não é mais o fim de added", () => { try { p.insert(3, 'z'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(p));
  t.expect('pieces', () => p.pieces, [
    { source: 'added', start: 1, length: 1 },
    { source: 'original', start: 0, length: 1 },
    { source: 'added', start: 0, length: 1 },
    { source: 'added', start: 2, length: 1 },
    { source: 'original', start: 1, length: 1 },
  ]);
  t.expect('o texto', () => whole(p), 'yaxzb');
});

test('Uma inserção vazia não muda nada', (t, P) => {
  let p: any = null;
  t.do("new PieceTable('ab'); insert(1, '')", () => {
    p = new P.PieceTable('ab');
    try { p.insert(1, ''); } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => inside(p));
  t.expect('pieces', () => p.pieces, [{ source: 'original', start: 0, length: 2 }]);
  t.expect('added', () => p.added, '');
});

test('delete fica com o que está fora do trecho', (t, P) => {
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
  t.expect('o texto', () => whole(p), 'e dois tres');
  t.expect('added guarda o que foi apagado', () => p.added, ' e');
});

test('delete dentro de um pedaço deixa dois', (t, P) => {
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

test('delete deixa como estão os pedaços antes do trecho', (t, P) => {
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
  t.expect('o texto', () => whole(p), 'um e dois');
});

test('Um pedaço apagado inteiro sai da lista', (t, P) => {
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
  t.expect('added guarda o que foi digitado, mesmo sem pedaço nele', () => p.added, ' e');
});

test('O editor roda na sua piece table', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'insert' || c.group === 'put'), words, 'pieces');
});
