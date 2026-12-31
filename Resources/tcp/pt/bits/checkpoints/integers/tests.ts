// Testes dos inteiros. Os bytes das listas estão em hexadecimal.

test('Um número pequeno ainda ocupa 2 bytes', (t, P) => {
  t.expect('writeU16(80)', () => P.writeU16(80), [0, 80]);
  t.expect('writeU16(0)', () => P.writeU16(0), [0, 0]);
});

test('O byte mais significativo primeiro', (t, P) => {
  t.expect('writeU16(8080)', () => P.writeU16(8080), [0x1f, 0x90]);
  t.expect('writeU16(65535)', () => P.writeU16(65535), [0xff, 0xff]);
});

test('Ler 2 bytes', (t, P) => {
  t.expect('readU16([0x1f, 0x90], 0)', () => P.readU16([0x1f, 0x90], 0), 8080);
  t.expect('readU16([0x00, 0x50], 0)', () => P.readU16([0x00, 0x50], 0), 80);
});

test('Ler do meio da lista', (t, P) => {
  t.expect('readU16([0xc3, 0x50, 0x00, 0x50], 2)', () => P.readU16([0xc3, 0x50, 0x00, 0x50], 2), 80);
  t.expect('readU32([9, 9, 0, 0, 1, 0], 2)', () => P.readU32([9, 9, 0, 0, 1, 0], 2), 256);
});

test('4 bytes', (t, P) => {
  t.expect('writeU32(1)', () => P.writeU32(1), [0, 0, 0, 1]);
  t.expect('writeU32(0x12345678)', () => P.writeU32(0x12345678), [0x12, 0x34, 0x56, 0x78]);
});

test('O número de sequência de ana, perto do topo', (t, P) => {
  t.expect('writeU32(4294966796)', () => P.writeU32(4294966796), [0xff, 0xff, 0xfe, 0x0c]);
});

test('Ler 32 bits não dá número negativo', (t, P) => {
  t.expect('readU32([0xff, 0xff, 0xfe, 0x0c], 0)', () => P.readU32([0xff, 0xff, 0xfe, 0x0c], 0), 4294966796);
  t.expect('readU32([0x80, 0x00, 0x00, 0x00], 0)', () => P.readU32([0x80, 0, 0, 0], 0), 2147483648);
});

test('A ordem da placa', (t, P) => {
  t.expect('readU16LE([0xdc, 0x05], 0)', () => P.readU16LE([0xdc, 0x05], 0), 1500);
  t.expect('readU16LE([7, 0x00, 0x01], 1)', () => P.readU16LE([7, 0x00, 0x01], 1), 256);
});

test('A porta 80 lida ao contrário', (t, P) => {
  t.expect('readU16([0x00, 0x50], 0)', () => P.readU16([0, 0x50], 0), 80);
  t.expect('readU16LE([0x00, 0x50], 0)', () => P.readU16LE([0, 0x50], 0), 20480);
});

test('Ida e volta', (t, P) => {
  t.expect('quais de 0, 1, 255, 256, 40000 e 65535 não sobrevivem em 16 bits',
    () => [0, 1, 255, 256, 40000, 65535].filter(n => P.readU16(P.writeU16(n), 0) !== n), []);
  t.expect('quais de 0, 65536, 2147483648 e 4294967295 não sobrevivem em 32 bits',
    () => [0, 65536, 2147483648, 4294967295].filter(n => P.readU32(P.writeU32(n), 0) !== n), []);
});
