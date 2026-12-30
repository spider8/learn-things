// Testes do gap buffer. A figura mostra o array, com o buraco sombreado.

const words: VimWords = {
  keys: c => `${JSON.stringify(c.lines)}, cursor em ${c.at.row},${c.at.col}: ${c.keys}`,
  result: 'texto, cursor e registrador, como o Vim deixa',
  all: n => `${n} casos iguais aos do Vim`,
};

function inside(b: any): unknown {
  return b ? { chars: b.chars, gapStart: b.gapStart, gapEnd: b.gapEnd } : null;
}

function gapOf(b: any): unknown {
  return { gapStart: b.gapStart, gapEnd: b.gapEnd };
}

test('Um buffer novo tem o buraco depois do texto', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abc', 4)", () => { b = new P.GapBuffer('abc', 4); }, () => inside(b));
  t.expect('o buraco', () => gapOf(b), { gapStart: 3, gapEnd: 7 });
  t.expect('chars.length', () => b.chars.length, 7);
  t.expect('length', () => b.length, 3);
  t.expect('slice(0, 3)', () => b.slice(0, 3), 'abc');
});

test('Digitar no buraco o preenche', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abc', 4)", () => { b = new P.GapBuffer('abc', 4); }, () => inside(b));
  t.do("insert(3, 'd')", () => { try { b.insert(3, 'd'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('o buraco', () => gapOf(b), { gapStart: 4, gapEnd: 7 });
  t.expect('slice(0, 4)', () => b.slice(0, 4), 'abcd');
});

test('Uma inserção que cabe certinho não faz o array crescer', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abc', 2)", () => { b = new P.GapBuffer('abc', 2); }, () => inside(b));
  t.do("insert(3, 'de')", () => { try { b.insert(3, 'de'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(0, 5)', () => b.slice(0, 5), 'abcde');
  t.expect('o buraco, cheio', () => gapOf(b), { gapStart: 5, gapEnd: 5 });
});

test('moveGap leva o que está no caminho para o outro lado', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abc', 4)", () => { b = new P.GapBuffer('abc', 4); }, () => inside(b));
  t.do('moveGap(0)', () => { try { b.moveGap(0); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('o buraco', () => gapOf(b), { gapStart: 0, gapEnd: 4 });
  t.expect('chars.slice(4)', () => b.chars.slice(4), ['a', 'b', 'c']);
  t.expect('slice(0, 3)', () => b.slice(0, 3), 'abc');
  t.do('moveGap(2)', () => { try { b.moveGap(2); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('o buraco', () => gapOf(b), { gapStart: 2, gapEnd: 6 });
  t.expect('as células do buraco', () => b.chars.slice(b.gapStart, b.gapEnd), ['', '', '', '']);
  t.expect('slice(0, 3)', () => b.slice(0, 3), 'abc');
});

test('Digitar noutro lugar move o buraco antes', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abc', 4)", () => { b = new P.GapBuffer('abc', 4); }, () => inside(b));
  t.do("insert(1, 'X')", () => { try { b.insert(1, 'X'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('o buraco, logo depois do X', () => gapOf(b), { gapStart: 2, gapEnd: 5 });
  t.expect('slice(0, 4)', () => b.slice(0, 4), 'aXbc');
  t.expect('length', () => b.length, 4);
});

test('delete só alarga o buraco', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abcd', 2)", () => { b = new P.GapBuffer('abcd', 2); }, () => inside(b));
  t.do('delete(1, 3)', () => { try { b.delete(1, 3); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('o buraco', () => gapOf(b), { gapStart: 1, gapEnd: 5 });
  t.expect('as células do buraco', () => b.chars.slice(b.gapStart, b.gapEnd), ['', '', '', '']);
  t.expect('slice(0, 2)', () => b.slice(0, 2), 'ad');
  t.expect('length', () => b.length, 2);
});

test('Um buraco cheio faz o array no mínimo dobrar', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('ab', 2)", () => { b = new P.GapBuffer('ab', 2); }, () => inside(b));
  t.do("insert(2, 'cdefg')", () => { try { b.insert(2, 'cdefg'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(0, 7)', () => b.slice(0, 7), 'abcdefg');
  const least = 'pelo menos 8';
  t.expect('chars.length, pelo menos 2 × 4', () => (b.chars.length >= 8 ? least : String(b.chars.length)), least);
  t.expect('gapStart', () => b.gapStart, 7);
  t.expect('células do buraco que não estão vazias', () => b.chars.slice(b.gapStart, b.gapEnd).filter((c: string) => c !== ''), []);
  t.expect('chars.length - (gapEnd - gapStart)', () => b.chars.length - (b.gapEnd - b.gapStart), 7);
});

test('Mover um buraco sem células vazias não perde nada', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('abc', 2)", () => { b = new P.GapBuffer('abc', 2); }, () => inside(b));
  t.do("insert(3, 'de'): o buraco fica cheio", () => { try { b.insert(3, 'de'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.do('moveGap(1)', () => { try { b.moveGap(1); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(0, 5)', () => b.slice(0, 5), 'abcde');
  t.do('moveGap(4)', () => { try { b.moveGap(4); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(0, 5)', () => b.slice(0, 5), 'abcde');
  t.do("insert(0, 'X')", () => { try { b.insert(0, 'X'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(0, 6)', () => b.slice(0, 6), 'Xabcde');
});

test('Um texto maior que o array inteiro ainda cabe', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('ab', 1)", () => { b = new P.GapBuffer('ab', 1); }, () => inside(b));
  t.do("insert(1, 'um dois tres')", () => { try { b.insert(1, 'um dois tres'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(0, 14)', () => b.slice(0, 14), 'aum dois tresb');
  t.expect('length', () => b.length, 14);
});

test('Um emoji ocupa duas células', (t, P) => {
  let b: any = null;
  // Sem figura aqui: meio emoji numa célula não é um caractere que dê para desenhar.
  t.do("new GapBuffer('😀', 4)", () => { b = new P.GapBuffer('😀', 4); }, () => null);
  t.expect('o buraco', () => gapOf(b), { gapStart: 2, gapEnd: 6 });
  t.expect('length', () => b.length, 2);
  t.do("insert(2, '👍')", () => { try { b.insert(2, '👍'); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => null);
  t.expect('length', () => b.length, 4);
  t.expect("slice(0, 4) === '😀👍'", () => b.slice(0, 4) === '😀👍', true);
});

test('Digitar um texto longo faz o array crescer poucas vezes', (t, P) => {
  let b: any = null;
  let grown = 0;
  t.do("new GapBuffer('', 2), e depois insert(i, 'x') 200 vezes", () => {
    b = new P.GapBuffer('', 2);
    let size = b.chars.length;
    try {
      for (let i = 0; i < 200; i++) {
        b.insert(i, 'x');
        if (b.chars.length !== size) grown++;
        size = b.chars.length;
      }
    } catch (e) { if (__tests.isMistake(e)) throw e; }
  }, () => null);
  t.expect('length', () => b.length, 200);
  const limit = 'no máximo 10';
  t.expect('quantas vezes o array cresceu', () => (grown <= 10 ? limit : String(grown)), limit);
});

test('slice pula o buraco', (t, P) => {
  let b: any = null;
  t.do("new GapBuffer('um dois', 3)", () => { b = new P.GapBuffer('um dois', 3); }, () => inside(b));
  t.do('moveGap(3)', () => { try { b.moveGap(3); } catch (e) { if (__tests.isMistake(e)) throw e; } }, () => inside(b));
  t.expect('slice(1, 5)', () => b.slice(1, 5), 'm do');
  t.expect('slice(3, 7)', () => b.slice(3, 7), 'dois');
  t.expect('slice(0, 3)', () => b.slice(0, 3), 'um ');
  t.expect('o buraco: ler não o move', () => gapOf(b), { gapStart: 3, gapEnd: 6 });
});

test('O editor roda no seu gap buffer', (t, P) => {
  checkVim(t, P, vimCases(c => c.group === 'ops' || c.group === 'insert'), words, 'gap');
});
