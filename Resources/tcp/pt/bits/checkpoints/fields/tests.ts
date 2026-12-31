// Testes das funções de campos. O cabeçalho é o de um pacote IPv4 que não pode ser partido.

const HEADER = [0x45, 0x00, 0x00, 0x28, 0x1c, 0x46, 0x40, 0x00, 0x40, 0x06, 0xb1, 0xe6, 0xc0, 0xa8, 0x07, 0x0a];

test('Versão e tamanho, em 0x45', (t, P) => {
  t.expect('highNibble(0x45)', () => P.highNibble(0x45), 4);
  t.expect('lowNibble(0x45)', () => P.lowNibble(0x45), 5);
});

test('Metades cheias de uns', (t, P) => {
  t.expect('highNibble(0xf0)', () => P.highNibble(0xf0), 15);
  t.expect('lowNibble(0xf0)', () => P.lowNibble(0xf0), 0);
  t.expect('lowNibble(0x0f)', () => P.lowNibble(0x0f), 15);
});

test('Juntar as metades', (t, P) => {
  t.expect('joinNibbles(4, 5)', () => P.joinNibbles(4, 5), 0x45);
  t.expect('joinNibbles(0, 15)', () => P.joinNibbles(0, 15), 0x0f);
});

test('A ordem importa ao juntar', (t, P) => {
  t.expect('joinNibbles(5, 4)', () => P.joinNibbles(5, 4), 0x54);
});

test('readBits: as mesmas duas metades', (t, P) => {
  t.expect('readBits([0x45], 0, 4)', () => P.readBits([0x45], 0, 4), 4);
  t.expect('readBits([0x45], 4, 4)', () => P.readBits([0x45], 4, 4), 5);
});

test('O bit 0 é o mais significativo', (t, P) => {
  t.expect('readBits([0x80], 0, 1)', () => P.readBits([0x80], 0, 1), 1);
  t.expect('readBits([0x80], 7, 1)', () => P.readBits([0x80], 7, 1), 0);
});

test('Um bit só, no meio: o DF', (t, P) => {
  t.expect('readBits(header, 49, 1)', () => P.readBits(HEADER, 49, 1), 1);
  t.expect('readBits(header, 50, 1)', () => P.readBits(HEADER, 50, 1), 0);
});

test('Um campo que passa por dois bytes', (t, P) => {
  t.expect('readBits([0x12, 0x34], 4, 8)', () => P.readBits([0x12, 0x34], 4, 8), 0x23);
  t.expect('readBits([0x1f, 0xff], 3, 13)', () => P.readBits([0x1f, 0xff], 3, 13), 8191);
});

test('Bytes inteiros', (t, P) => {
  t.expect('readBits(header, 16, 16)', () => P.readBits(HEADER, 16, 16), 40);
  t.expect('readBits(header, 64, 8)', () => P.readBits(HEADER, 64, 8), 64);
});

test('32 bits não ficam negativos', (t, P) => {
  t.expect('readBits(header, 96, 32)', () => P.readBits(HEADER, 96, 32), 3232237322);
});
