// Tests of the hexadecimal functions.

const ERROR = 'throws an error';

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

test('One byte, two digits', (t, P) => {
  t.expect('toHex([69])', () => P.toHex([69]), '45');
  t.expect('toHex([255])', () => P.toHex([255]), 'ff');
});

test('Small bytes keep the zero on the left', (t, P) => {
  t.expect('toHex([7])', () => P.toHex([7]), '07');
  t.expect('toHex([0])', () => P.toHex([0]), '00');
});

test('A space between bytes, and only between them', (t, P) => {
  t.expect('toHex([69, 0, 7])', () => P.toHex([69, 0, 7]), '45 00 07');
  t.expect('characters in toHex of 20 bytes', () => P.toHex(new Array(20).fill(171)).length, 59);
});

test('Eight bits, the most significant first', (t, P) => {
  t.expect('toBits(5)', () => P.toBits(5), '00000101');
  t.expect('toBits(128)', () => P.toBits(128), '10000000');
});

test('All bits off and all on', (t, P) => {
  t.expect('toBits(0)', () => P.toBits(0), '00000000');
  t.expect('toBits(255)', () => P.toBits(255), '11111111');
});

test('Text back to bytes', (t, P) => {
  reads(t, P, '45 00 07', [69, 0, 7]);
});

test('Uppercase counts', (t, P) => {
  reads(t, P, 'FF 0A c0', [255, 10, 192]);
});

test('Spaces and line breaks do not matter', (t, P) => {
  reads(t, P, '4500 07', [69, 0, 7]);
  reads(t, P, '  45\n00 0 7 ', [69, 0, 7]);
});

test('A letter that is not a digit', (t, P) => {
  reads(t, P, '4g', ERROR);
  reads(t, P, '0x45', ERROR);
});

test('Half a byte at the end', (t, P) => {
  reads(t, P, '45 0', ERROR);
});

test('Nothing at all is an empty list', (t, P) => {
  t.expect('toHex([])', () => P.toHex([]), '');
  reads(t, P, '', []);
  t.expect('toHex([1])', () => P.toHex([1]), '01');
});

test('There and back, all 256', (t, P) => {
  const all = Array.from({ length: 256 }, (_, i) => i);
  t.expect('fromHex(toHex(...)) of every byte is the same list', () => __tests.same(P.fromHex(P.toHex(all)), all), true);
});
