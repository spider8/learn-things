// Testes da varint. Os bytes aparecem em hexadecimal, como num dump do arquivo.

function hex(bytes: Uint8Array): string {
  return [...bytes].map(b => b.toString(16).padStart(2, '0')).join(' ');
}

function fresh(t: TestContext, size: number, fill = 0): Uint8Array {
  const buffer = new Uint8Array(size).fill(fill);
  t.do(`new Uint8Array(${size})` + (fill ? `.fill(0x${fill.toString(16)})` : ''), () => {}, () => hex(buffer));
  return buffer;
}

// Escreve value num buffer só dele e confere os bytes e o tamanho devolvido.
function writes(t: TestContext, P: TestPieces, value: number, bytes: string): void {
  const buffer = fresh(t, 9);
  let used = 0;
  t.do(`putVarint(buffer, 0, ${value})`, () => { used = P.putVarint(buffer, 0, value); }, () => hex(buffer));
  t.expect('putVarint(...)', () => used, bytes.split(' ').length);
  t.expect(`buffer.slice(0, ${bytes.split(' ').length})`, () => hex(buffer.slice(0, bytes.split(' ').length)), bytes);
}

function throws(action: () => unknown): boolean {
  try {
    action();
    return false;
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return true;
  }
}

test('Números pequenos ocupam um byte', (t, P) => {
  t.expect('varintLength(0)', () => P.varintLength(0), 1);
  t.expect('varintLength(127)', () => P.varintLength(127), 1);
  writes(t, P, 0, '00');
  writes(t, P, 5, '05');
  writes(t, P, 127, '7f');
});

test('128 precisa de um segundo byte', (t, P) => {
  t.expect('varintLength(128)', () => P.varintLength(128), 2);
  writes(t, P, 128, '81 00');
  writes(t, P, 300, '82 2c');
});

test('O bit alto diz que vem outro byte', (t, P) => {
  writes(t, P, 16383, 'ff 7f');
  writes(t, P, 16384, '81 80 00');
  writes(t, P, 4096, 'a0 00');
});

test('O tamanho em cada fronteira', (t, P) => {
  for (let k = 1; k <= 7; k++) {
    t.expect(`varintLength(2 ** ${7 * k} - 1)`, () => P.varintLength(2 ** (7 * k) - 1), k);
    t.expect(`varintLength(2 ** ${7 * k})`, () => P.varintLength(2 ** (7 * k)), k + 1);
  }
});

test('O maior inteiro', (t, P) => {
  t.expect('varintLength(2 ** 53 - 1)', () => P.varintLength(2 ** 53 - 1), 8);
  writes(t, P, 2 ** 53 - 1, '8f ff ff ff ff ff ff 7f');
});

test('Escreve a partir de um ponto e não toca no resto', (t, P) => {
  const buffer = fresh(t, 6, 0xaa);
  let used = 0;
  t.do('putVarint(buffer, 2, 200)', () => { used = P.putVarint(buffer, 2, 200); }, () => hex(buffer));
  t.expect('putVarint(...)', () => used, 2);
  t.expect('buffer', () => hex(buffer), 'aa aa 81 48 aa aa');
});

test('Lê de volta o que escreveu', (t, P) => {
  for (const value of [0, 1, 127, 128, 255, 4096, 65535, 2 ** 31, 2 ** 32 + 7, 2 ** 53 - 1]) {
    const buffer = new Uint8Array(9);
    let used = 0;
    t.do(`putVarint(buffer, 0, ${value})`, () => { used = P.putVarint(buffer, 0, value); }, () => hex(buffer));
    t.expect('getVarint(buffer, 0)', () => P.getVarint(buffer, 0), { value, size: used });
  }
});

test('Lê a partir de um ponto', (t, P) => {
  const buffer = Uint8Array.from([0x07, 0x81, 0x00, 0x05]);
  t.do('buffer = 07 81 00 05', () => {}, () => hex(buffer));
  t.expect('getVarint(buffer, 0)', () => P.getVarint(buffer, 0), { value: 7, size: 1 });
  t.expect('getVarint(buffer, 1)', () => P.getVarint(buffer, 1), { value: 128, size: 2 });
  t.expect('getVarint(buffer, 3)', () => P.getVarint(buffer, 3), { value: 5, size: 1 });
});

test('Recusa o que não é varint', (t, P) => {
  const buffer = new Uint8Array(9);
  // O que vale ainda passa: uma função que falta não é uma recusa.
  t.expect('putVarint(buffer, 0, 1)', () => P.putVarint(buffer, 0, 1), 1);
  t.expect('getVarint(01, 0)', () => P.getVarint(Uint8Array.from([0x01]), 0), { value: 1, size: 1 });
  t.expect('putVarint(buffer, 0, -1) lança erro', () => throws(() => P.putVarint(buffer, 0, -1)), true);
  t.expect('putVarint(buffer, 0, 1.5) lança erro', () => throws(() => P.putVarint(buffer, 0, 1.5)), true);
  t.expect('putVarint(buffer, 0, 2 ** 53) lança erro', () => throws(() => P.putVarint(buffer, 0, 2 ** 53)), true);
  const cut = Uint8Array.from([0x81, 0x80]);
  t.expect('getVarint(81 80, 0) lança erro', () => throws(() => P.getVarint(cut, 0)), true);
});

test('Recusa o que passa de 2^53 - 1', (t, P) => {
  // O maior número do curso ainda é lido.
  const largest = Uint8Array.from([0x8f, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]);
  t.expect('getVarint(8f ff ff ff ff ff ff 7f, 0)', () => P.getVarint(largest, 0), { value: 2 ** 53 - 1, size: 8 });
  // 2^53 cabe em 8 bytes de varint, mas não num número exato.
  const tooBig = Uint8Array.from([0x90, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x00]);
  t.expect('getVarint(90 80 80 80 80 80 80 00, 0) lança erro: é 2^53', () => throws(() => P.getVarint(tooBig, 0)), true);
  // O oitavo byte ainda pede outro: é a varint de 9 bytes do SQLite, que o curso não lê.
  const nine = Uint8Array.from([0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]);
  t.expect('getVarint(80 80 80 80 80 80 80 80 01, 0) lança erro: 9 bytes', () => throws(() => P.getVarint(nine, 0)), true);
});
