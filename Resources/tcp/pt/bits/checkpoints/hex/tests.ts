// Testes das funções de hexadecimal.

const ERROR = 'lança um erro';

function attempt(fn: () => unknown): unknown {
  try {
    return fn();
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return ERROR;
  }
}

function reads(t: TestContext, P: TestPieces, text: string, expected: unknown): void {
  t.expect(`fromHex(${JSON.stringify(text)})`, () => attempt(() => P.fromHex(text)), expected);
}

test('Um byte, dois dígitos', (t, P) => {
  t.expect('toHex([69])', () => P.toHex([69]), '45');
  t.expect('toHex([255])', () => P.toHex([255]), 'ff');
});

test('Bytes pequenos ficam com o zero à esquerda', (t, P) => {
  t.expect('toHex([7])', () => P.toHex([7]), '07');
  t.expect('toHex([0])', () => P.toHex([0]), '00');
});

test('Um espaço entre os bytes, e só entre eles', (t, P) => {
  t.expect('toHex([69, 0, 7])', () => P.toHex([69, 0, 7]), '45 00 07');
  t.expect('caracteres em toHex de 20 bytes', () => P.toHex(new Array(20).fill(171)).length, 59);
});

test('Oito bits, o mais significativo primeiro', (t, P) => {
  t.expect('toBits(5)', () => P.toBits(5), '00000101');
  t.expect('toBits(128)', () => P.toBits(128), '10000000');
});

test('Todos os bits desligados e todos ligados', (t, P) => {
  t.expect('toBits(0)', () => P.toBits(0), '00000000');
  t.expect('toBits(255)', () => P.toBits(255), '11111111');
});

test('Do texto de volta aos bytes', (t, P) => {
  reads(t, P, '45 00 07', [69, 0, 7]);
});

test('Maiúsculas valem', (t, P) => {
  reads(t, P, 'FF 0A c0', [255, 10, 192]);
});

test('Espaços e quebras de linha não importam', (t, P) => {
  reads(t, P, '4500 07', [69, 0, 7]);
  reads(t, P, '  45\n00 0 7 ', [69, 0, 7]);
});

test('Uma letra que não é dígito', (t, P) => {
  reads(t, P, '4g', ERROR);
  reads(t, P, '0x45', ERROR);
});

test('Meio byte no fim', (t, P) => {
  reads(t, P, '45 0', ERROR);
});

test('Nada é uma lista vazia', (t, P) => {
  t.expect('toHex([])', () => P.toHex([]), '');
  reads(t, P, '', []);
  t.expect('toHex([1])', () => P.toHex([1]), '01');
});

test('Ida e volta, os 256', (t, P) => {
  const all = Array.from({ length: 256 }, (_, i) => i);
  t.expect('fromHex(toHex(...)) de todos os bytes dá a mesma lista', () => __tests.same(P.fromHex(P.toHex(all)), all), true);
});
