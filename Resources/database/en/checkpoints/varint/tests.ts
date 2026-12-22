// Varint tests. The bytes show in hex, the way a hex dump of the file shows them.

function hex(bytes: Uint8Array): string {
  return [...bytes].map(b => b.toString(16).padStart(2, '0')).join(' ');
}

function fresh(t: TestContext, size: number, fill = 0): Uint8Array {
  const buffer = new Uint8Array(size).fill(fill);
  t.do(`new Uint8Array(${size})` + (fill ? `.fill(0x${fill.toString(16)})` : ''), () => {}, () => hex(buffer));
  return buffer;
}

// Writes value into a buffer of its own and checks the bytes and the length returned.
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

test('Small numbers take one byte', (t, P) => {
  t.expect('varintLength(0)', () => P.varintLength(0), 1);
  t.expect('varintLength(127)', () => P.varintLength(127), 1);
  writes(t, P, 0, '00');
  writes(t, P, 5, '05');
  writes(t, P, 127, '7f');
});

test('128 needs a second byte', (t, P) => {
  t.expect('varintLength(128)', () => P.varintLength(128), 2);
  writes(t, P, 128, '81 00');
  writes(t, P, 300, '82 2c');
});

test('The high bit says another byte follows', (t, P) => {
  writes(t, P, 16383, 'ff 7f');
  writes(t, P, 16384, '81 80 00');
  writes(t, P, 4096, 'a0 00');
});

test('Length at every boundary', (t, P) => {
  for (let k = 1; k <= 7; k++) {
    t.expect(`varintLength(2 ** ${7 * k} - 1)`, () => P.varintLength(2 ** (7 * k) - 1), k);
    t.expect(`varintLength(2 ** ${7 * k})`, () => P.varintLength(2 ** (7 * k)), k + 1);
  }
});

test('The largest integer', (t, P) => {
  t.expect('varintLength(2 ** 53 - 1)', () => P.varintLength(2 ** 53 - 1), 8);
  writes(t, P, 2 ** 53 - 1, '8f ff ff ff ff ff ff 7f');
});

test('Writes at an offset and touches nothing else', (t, P) => {
  const buffer = fresh(t, 6, 0xaa);
  let used = 0;
  t.do('putVarint(buffer, 2, 200)', () => { used = P.putVarint(buffer, 2, 200); }, () => hex(buffer));
  t.expect('putVarint(...)', () => used, 2);
  t.expect('buffer', () => hex(buffer), 'aa aa 81 48 aa aa');
});

test('Reads back what it wrote', (t, P) => {
  for (const value of [0, 1, 127, 128, 255, 4096, 65535, 2 ** 31, 2 ** 32 + 7, 2 ** 53 - 1]) {
    const buffer = new Uint8Array(9);
    let used = 0;
    t.do(`putVarint(buffer, 0, ${value})`, () => { used = P.putVarint(buffer, 0, value); }, () => hex(buffer));
    t.expect('getVarint(buffer, 0)', () => P.getVarint(buffer, 0), { value, size: used });
  }
});

test('Reads at an offset', (t, P) => {
  const buffer = Uint8Array.from([0x07, 0x81, 0x00, 0x05]);
  t.do('buffer = 07 81 00 05', () => {}, () => hex(buffer));
  t.expect('getVarint(buffer, 0)', () => P.getVarint(buffer, 0), { value: 7, size: 1 });
  t.expect('getVarint(buffer, 1)', () => P.getVarint(buffer, 1), { value: 128, size: 2 });
  t.expect('getVarint(buffer, 3)', () => P.getVarint(buffer, 3), { value: 5, size: 1 });
});

test('Refuses what is not a varint', (t, P) => {
  const buffer = new Uint8Array(9);
  // What is valid still goes through, so a missing function is not a refusal.
  t.expect('putVarint(buffer, 0, 1)', () => P.putVarint(buffer, 0, 1), 1);
  t.expect('getVarint(01, 0)', () => P.getVarint(Uint8Array.from([0x01]), 0), { value: 1, size: 1 });
  t.expect('putVarint(buffer, 0, -1) throws', () => throws(() => P.putVarint(buffer, 0, -1)), true);
  t.expect('putVarint(buffer, 0, 1.5) throws', () => throws(() => P.putVarint(buffer, 0, 1.5)), true);
  t.expect('putVarint(buffer, 0, 2 ** 53) throws', () => throws(() => P.putVarint(buffer, 0, 2 ** 53)), true);
  const cut = Uint8Array.from([0x81, 0x80]);
  t.expect('getVarint(81 80, 0) throws', () => throws(() => P.getVarint(cut, 0)), true);
});

test('Refuses what goes past 2^53 - 1', (t, P) => {
  // The largest number in the course is still read.
  const largest = Uint8Array.from([0x8f, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]);
  t.expect('getVarint(8f ff ff ff ff ff ff 7f, 0)', () => P.getVarint(largest, 0), { value: 2 ** 53 - 1, size: 8 });
  // 2^53 fits in 8 varint bytes, but not in an exact number.
  const tooBig = Uint8Array.from([0x90, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x00]);
  t.expect('getVarint(90 80 80 80 80 80 80 00, 0) throws: it is 2^53', () => throws(() => P.getVarint(tooBig, 0)), true);
  // The eighth byte still asks for another: SQLite's 9-byte varint, which the course does not read.
  const nine = Uint8Array.from([0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]);
  t.expect('getVarint(80 80 80 80 80 80 80 80 01, 0) throws: 9 bytes', () => throws(() => P.getVarint(nine, 0)), true);
});
