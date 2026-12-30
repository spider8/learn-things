// Testes do registro. Os bytes aparecem em hexadecimal, como num dump do arquivo.

function hex(bytes: Uint8Array): string {
  return [...bytes].map(b => b.toString(16).padStart(2, '0')).join(' ');
}

function unhex(text: string): Uint8Array {
  return Uint8Array.from(text.split(' ').filter(Boolean).map(b => parseInt(b, 16)));
}

function show(values: Value[]): string {
  return '[' + values.map(v => (typeof v === 'string' && v.length > 12 ? JSON.stringify(v.slice(0, 12)) + '…' : JSON.stringify(v))).join(', ') + ']';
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

// Codifica os valores e confere cada byte do registro.
function encodes(t: TestContext, P: TestPieces, values: Value[], bytes: string): void {
  let record = new Uint8Array(0);
  t.do(`encodeRecord(${show(values)})`, () => { record = P.encodeRecord(values); }, () => hex(record));
  t.expect('os bytes', () => hex(record), bytes);
}

// O tipo serial que encodeRecord escolhe para um valor: o segundo byte de um registro de uma coluna.
function typeOf(t: TestContext, P: TestPieces, value: number, type: number): void {
  t.expect(`encodeRecord([${value}])[1]`, () => P.encodeRecord([value])[1], type);
}

test('Uma linha vazia é só o tamanho do cabeçalho', (t, P) => {
  encodes(t, P, [], '01');
  t.expect('decodeRecord(01)', () => P.decodeRecord(unhex('01')), []);
});

test('NULL, 0 e 1 não ocupam bytes no corpo', (t, P) => {
  encodes(t, P, [null], '02 00');
  encodes(t, P, [null, 0, 1], '04 00 08 09');
});

test('Cada inteiro fica no menor tipo que o comporta', (t, P) => {
  typeOf(t, P, 2, 1);
  typeOf(t, P, 127, 1);
  typeOf(t, P, -128, 1);
  typeOf(t, P, 128, 2);
  typeOf(t, P, -129, 2);
  typeOf(t, P, 32768, 3);
  typeOf(t, P, 2 ** 23, 4);
  typeOf(t, P, -(2 ** 31), 4);
  typeOf(t, P, 2 ** 31, 5);
  typeOf(t, P, 2 ** 47 - 1, 5);
  typeOf(t, P, 2 ** 47, 6);
  typeOf(t, P, 2 ** 53 - 1, 6);
});

test('Inteiros são complemento de dois em big-endian', (t, P) => {
  encodes(t, P, [300], '02 02 01 2c');
  encodes(t, P, [-1], '02 01 ff');
  encodes(t, P, [-300], '02 02 fe d4');
  encodes(t, P, [2 ** 40], '02 05 01 00 00 00 00 00');
  encodes(t, P, [-(2 ** 53 - 1)], '02 06 ff e0 00 00 00 00 00 01');
});

test('Um número com fração é um float64', (t, P) => {
  encodes(t, P, [1.5], '02 07 3f f8 00 00 00 00 00 00');
  encodes(t, P, [-0.1], '02 07 bf b9 99 99 99 99 99 9a');
  encodes(t, P, [2 ** 60], '02 07 43 b0 00 00 00 00 00 00');
});

test('Texto é UTF-8, com o tamanho no tipo', (t, P) => {
  encodes(t, P, [''], '02 0d');
  encodes(t, P, ['hi'], '02 11 68 69');
  encodes(t, P, ['ação'], '02 19 61 c3 a7 c3 a3 6f');
});

test('Uma linha com várias colunas', (t, P) => {
  encodes(t, P, [7, 'ana', null, 2.5], '05 01 13 00 07 07 61 6e 61 40 04 00 00 00 00 00 00');
});

test('O tamanho do cabeçalho conta a própria varint', (t, P) => {
  let record = new Uint8Array(0);
  t.do('encodeRecord(126 × null)', () => { record = P.encodeRecord(new Array(126).fill(null)); }, () => hex(record.slice(0, 4)) + ' …');
  t.expect('record.length', () => record.length, 127);
  t.expect('record[0]', () => record[0], 127);
  t.do('encodeRecord(127 × null)', () => { record = P.encodeRecord(new Array(127).fill(null)); }, () => hex(record.slice(0, 4)) + ' …');
  t.expect('record.length', () => record.length, 129);
  t.expect('record.slice(0, 3)', () => hex(record.slice(0, 3)), '81 01 00');
  t.expect('decodeRecord(record).length', () => P.decodeRecord(record).length, 127);
});

test('Lê um registro escrito à mão', (t, P) => {
  const bytes = '05 01 13 00 07 07 61 6e 61 40 04 00 00 00 00 00 00';
  t.expect(`decodeRecord(${bytes})`, () => P.decodeRecord(unhex(bytes)), [7, 'ana', null, 2.5]);
  t.expect('decodeRecord(04 00 08 09)', () => P.decodeRecord(unhex('04 00 08 09')), [null, 0, 1]);
  const ints = '03 03 05 ff ff fe 00 00 00 00 00 2a';
  t.expect(`decodeRecord(${ints})`, () => P.decodeRecord(unhex(ints)), [-2, 42]);
});

test('Lê de volta todo tipo de valor', (t, P) => {
  const rows: Value[][] = [
    [0, 1, -1, 127, -128, 255, 65535, -65536],
    [2 ** 24, -(2 ** 31), 2 ** 32 + 7, -(2 ** 40), 2 ** 53 - 1, -(2 ** 53 - 1)],
    [3.25, -0.5, 1e-300, 1e300, 2 ** 60],
    ['', 'a', 'naïve', '日本', '🐘 elefante', "d'ávila"],
    [null, 'x'.repeat(200), null, 12, 'end'],
  ];
  for (const row of rows) {
    let record = new Uint8Array(0);
    t.do(`encodeRecord(${show(row)})`, () => { record = P.encodeRecord(row); }, () => hex(record.slice(0, 24)) + (record.length > 24 ? ' …' : ''));
    t.expect('decodeRecord(record)', () => P.decodeRecord(record), row);
  }
});

test('Lê um registro no meio de um buffer maior', (t, P) => {
  // Um registro costuma ser uma vista de uma página: não começa no byte 0 do buffer dele.
  const page = unhex('ee ee ee ee ee 03 07 01 40 04 00 00 00 00 00 00 09 ee ee');
  const record = page.subarray(5, 17);
  t.do('record = page.subarray(5, 17)', () => {}, () => hex(record));
  t.expect('decodeRecord(record)', () => P.decodeRecord(record), [2.5, 9]);
});

test('Um valor acaba no fim de bytes, e não no da página em volta', (t, P) => {
  // O registro tem 4 bytes e a página continua depois dele: os bytes que faltam não são da linha.
  const page = unhex('ee ee 02 04 00 01 86 a0 02 17 61 62 63 64 65 02 07 40 04 00 00 00 00 00 00');
  t.do('page = 25 bytes', () => {}, () => hex(page));
  t.expect('decodeRecord(page.subarray(2, 8))', () => P.decodeRecord(page.subarray(2, 8)), [100000]);
  t.expect('decodeRecord(page.subarray(2, 6)) lança: o inteiro está cortado', () => throws(() => P.decodeRecord(page.subarray(2, 6))), true);
  t.expect('decodeRecord(page.subarray(8, 12)) lança: o texto está cortado', () => throws(() => P.decodeRecord(page.subarray(8, 12))), true);
  t.expect('decodeRecord(page.subarray(15, 20)) lança: o float64 está cortado', () => throws(() => P.decodeRecord(page.subarray(15, 20))), true);
});

test('Recusa o que não sabe ler', (t, P) => {
  // O que vale ainda passa: uma função que falta não é uma recusa.
  t.expect('decodeRecord(02 17 61 62 63 64 65)', () => P.decodeRecord(unhex('02 17 61 62 63 64 65')), ['abcde']);
  t.expect('decodeRecord(02 17 61 62) lança erro (o texto passa do fim)', () => throws(() => P.decodeRecord(unhex('02 17 61 62'))), true);
  t.expect('decodeRecord(02 04 00 01) lança erro (o inteiro passa do fim)', () => throws(() => P.decodeRecord(unhex('02 04 00 01'))), true);
  t.expect('decodeRecord(02 0e 00) lança erro (um blob)', () => throws(() => P.decodeRecord(unhex('02 0e 00'))), true);
  t.expect('decodeRecord(02 0a) lança erro (tipo reservado)', () => throws(() => P.decodeRecord(unhex('02 0a'))), true);
  t.expect('decodeRecord(02 0b) lança erro (o outro tipo reservado)', () => throws(() => P.decodeRecord(unhex('02 0b'))), true);
  t.expect('decodeRecord(02 0c) lança erro (um blob vazio)', () => throws(() => P.decodeRecord(unhex('02 0c'))), true);
});

test('Um inteiro de 8 bytes além de 2^53 - 1 é recusado', (t, P) => {
  const largest = '02 06 00 1f ff ff ff ff ff ff';
  t.expect(`decodeRecord(${largest})`, () => P.decodeRecord(unhex(largest)), [2 ** 53 - 1]);
  const smallest = '02 06 ff e0 00 00 00 00 00 01';
  t.expect(`decodeRecord(${smallest})`, () => P.decodeRecord(unhex(smallest)), [-(2 ** 53 - 1)]);
  const over = '02 06 00 20 00 00 00 00 00 00';
  t.expect(`decodeRecord(${over}) lança erro: é 2^53`, () => throws(() => P.decodeRecord(unhex(over))), true);
  const under = '02 06 ff e0 00 00 00 00 00 00';
  t.expect(`decodeRecord(${under}) lança erro: é -2^53`, () => throws(() => P.decodeRecord(unhex(under))), true);
});
