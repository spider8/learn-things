// Tests of the integers. The bytes of the lists are written in hexadecimal.

test('A small number still takes 2 bytes', (t, P) => {
  t.expect('writeU16(80)', () => P.writeU16(80), [0, 80]);
  t.expect('writeU16(0)', () => P.writeU16(0), [0, 0]);
});

test('The most significant byte first', (t, P) => {
  t.expect('writeU16(8080)', () => P.writeU16(8080), [0x1f, 0x90]);
  t.expect('writeU16(65535)', () => P.writeU16(65535), [0xff, 0xff]);
});

test('Reading 2 bytes', (t, P) => {
  t.expect('readU16([0x1f, 0x90], 0)', () => P.readU16([0x1f, 0x90], 0), 8080);
  t.expect('readU16([0x00, 0x50], 0)', () => P.readU16([0x00, 0x50], 0), 80);
});

test('Reading from the middle of the list', (t, P) => {
  t.expect('readU16([0xc3, 0x50, 0x00, 0x50], 2)', () => P.readU16([0xc3, 0x50, 0x00, 0x50], 2), 80);
  t.expect('readU32([9, 9, 0, 0, 1, 0], 2)', () => P.readU32([9, 9, 0, 0, 1, 0], 2), 256);
});

test('4 bytes', (t, P) => {
  t.expect('writeU32(1)', () => P.writeU32(1), [0, 0, 0, 1]);
  t.expect('writeU32(0x12345678)', () => P.writeU32(0x12345678), [0x12, 0x34, 0x56, 0x78]);
});

test('ana\'s sequence number, close to the top', (t, P) => {
  t.expect('writeU32(4294966796)', () => P.writeU32(4294966796), [0xff, 0xff, 0xfe, 0x0c]);
});

test('Reading 32 bits does not give a negative number', (t, P) => {
  t.expect('readU32([0xff, 0xff, 0xfe, 0x0c], 0)', () => P.readU32([0xff, 0xff, 0xfe, 0x0c], 0), 4294966796);
  t.expect('readU32([0x80, 0x00, 0x00, 0x00], 0)', () => P.readU32([0x80, 0, 0, 0], 0), 2147483648);
});

test('The card\'s order', (t, P) => {
  t.expect('readU16LE([0xdc, 0x05], 0)', () => P.readU16LE([0xdc, 0x05], 0), 1500);
  t.expect('readU16LE([7, 0x00, 0x01], 1)', () => P.readU16LE([7, 0x00, 0x01], 1), 256);
});

test('Port 80 read backwards', (t, P) => {
  t.expect('readU16([0x00, 0x50], 0)', () => P.readU16([0, 0x50], 0), 80);
  t.expect('readU16LE([0x00, 0x50], 0)', () => P.readU16LE([0, 0x50], 0), 20480);
});

test('There and back', (t, P) => {
  t.expect('which of 0, 1, 255, 256, 40000 and 65535 do not survive 16 bits',
    () => [0, 1, 255, 256, 40000, 65535].filter(n => P.readU16(P.writeU16(n), 0) !== n), []);
  t.expect('which of 0, 65536, 2147483648 and 4294967295 do not survive 32 bits',
    () => [0, 65536, 2147483648, 4294967295].filter(n => P.readU32(P.writeU32(n), 0) !== n), []);
});
