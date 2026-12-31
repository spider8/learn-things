// Tests of the field functions. The header is that of an IPv4 packet that may not be split.

const HEADER = [0x45, 0x00, 0x00, 0x28, 0x1c, 0x46, 0x40, 0x00, 0x40, 0x06, 0xb1, 0xe6, 0xc0, 0xa8, 0x07, 0x0a];

test('Version and size, in 0x45', (t, P) => {
  t.expect('highNibble(0x45)', () => P.highNibble(0x45), 4);
  t.expect('lowNibble(0x45)', () => P.lowNibble(0x45), 5);
});

test('Halves full of ones', (t, P) => {
  t.expect('highNibble(0xf0)', () => P.highNibble(0xf0), 15);
  t.expect('lowNibble(0xf0)', () => P.lowNibble(0xf0), 0);
  t.expect('lowNibble(0x0f)', () => P.lowNibble(0x0f), 15);
});

test('Putting the halves together', (t, P) => {
  t.expect('joinNibbles(4, 5)', () => P.joinNibbles(4, 5), 0x45);
  t.expect('joinNibbles(0, 15)', () => P.joinNibbles(0, 15), 0x0f);
});

test('Order matters when joining', (t, P) => {
  t.expect('joinNibbles(5, 4)', () => P.joinNibbles(5, 4), 0x54);
});

test('readBits: the same two halves', (t, P) => {
  t.expect('readBits([0x45], 0, 4)', () => P.readBits([0x45], 0, 4), 4);
  t.expect('readBits([0x45], 4, 4)', () => P.readBits([0x45], 4, 4), 5);
});

test('Bit 0 is the most significant', (t, P) => {
  t.expect('readBits([0x80], 0, 1)', () => P.readBits([0x80], 0, 1), 1);
  t.expect('readBits([0x80], 7, 1)', () => P.readBits([0x80], 7, 1), 0);
});

test('A single bit in the middle: DF', (t, P) => {
  t.expect('readBits(header, 49, 1)', () => P.readBits(HEADER, 49, 1), 1);
  t.expect('readBits(header, 50, 1)', () => P.readBits(HEADER, 50, 1), 0);
});

test('A field that crosses two bytes', (t, P) => {
  t.expect('readBits([0x12, 0x34], 4, 8)', () => P.readBits([0x12, 0x34], 4, 8), 0x23);
  t.expect('readBits([0x1f, 0xff], 3, 13)', () => P.readBits([0x1f, 0xff], 3, 13), 8191);
});

test('Whole bytes', (t, P) => {
  t.expect('readBits(header, 16, 16)', () => P.readBits(HEADER, 16, 16), 40);
  t.expect('readBits(header, 64, 8)', () => P.readBits(HEADER, 64, 8), 64);
});

test('32 bits do not turn negative', (t, P) => {
  t.expect('readBits(header, 96, 32)', () => P.readBits(HEADER, 96, 32), 3232237322);
});
