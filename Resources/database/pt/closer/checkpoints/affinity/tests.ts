// Testes da afinidade. Todo valor e toda mensagem esperados foram conferidos no /usr/bin/sqlite3.

// Uma tabela como o catálogo a entrega, a partir da lista de colunas de um CREATE TABLE.
function table(name: string, text: string, strict: boolean): TableInfo {
  const statement = parse(`CREATE TABLE ${name} (${text})`);
  return { name, root: 2, columns: statement.kind === 'create-table' ? statement.columns : [], strict };
}

function show(v: Value): string {
  return v === null ? 'NULL' : JSON.stringify(v).replace(/^"|"$/g, "'");
}

// A mensagem do erro que uma ação lança, ou null quando ela não lança nada.
function error(action: () => unknown): string | null {
  try {
    action();
    return null;
  } catch (e: any) {
    if (__tests.isMistake(e)) throw e;
    return String(e?.message ?? e);
  }
}

// O que o storeValue guarda numa coluna, pelo nome da coluna.
function stores(t: TestContext, P: TestPieces, into: TableInfo, column: string, value: Value, expected: Value): void {
  const position = into.columns.findIndex(c => c.name === column);
  t.expect(`storeValue(${into.name}, ${column}, ${show(value)})`, () => P.storeValue(into, position, value), expected);
}

function refuses(t: TestContext, P: TestPieces, into: TableInfo, column: string, value: Value, message: string): void {
  const position = into.columns.findIndex(c => c.name === column);
  t.expect(`erro do storeValue(${into.name}, ${column}, ${show(value)})`, () => error(() => P.storeValue(into, position, value)), message);
}

test('As cinco regras dão a afinidade de um tipo declarado', (t, P) => {
  const cases: [string, Affinity][] = [
    ['INTEGER', 'INTEGER'], ['INT', 'INTEGER'], ['BIGINT', 'INTEGER'], ['UNSIGNED BIG INT', 'INTEGER'], ['INT8', 'INTEGER'],
    ['VARCHAR(255)', 'TEXT'], ['CHARACTER(20)', 'TEXT'], ['NCHAR(55)', 'TEXT'], ['TEXT', 'TEXT'], ['CLOB', 'TEXT'],
    ['BLOB', 'BLOB'], ['', 'BLOB'],
    ['REAL', 'REAL'], ['DOUBLE', 'REAL'], ['DOUBLE PRECISION', 'REAL'], ['FLOAT', 'REAL'],
    ['NUMERIC', 'NUMERIC'], ['DECIMAL(10, 5)', 'NUMERIC'], ['BOOLEAN', 'NUMERIC'], ['DATE', 'NUMERIC'], ['DATETIME', 'NUMERIC'],
  ];
  for (const [type, affinity] of cases) t.expect(`typeAffinity('${type}', false)`, () => P.typeAffinity(type, false), affinity);
});

test('Uma regra de antes ganha de uma de depois', (t, P) => {
  t.expect("typeAffinity('CHARINT', false)", () => P.typeAffinity('CHARINT', false), 'INTEGER');
  t.expect("typeAffinity('FLOATING POINT', false)", () => P.typeAffinity('FLOATING POINT', false), 'INTEGER');
  t.expect("typeAffinity('POINT', false)", () => P.typeAffinity('POINT', false), 'INTEGER');
  t.expect("typeAffinity('TEXTBLOB', false)", () => P.typeAffinity('TEXTBLOB', false), 'TEXT');
  t.expect("typeAffinity('BLOBDOUBLE', false)", () => P.typeAffinity('BLOBDOUBLE', false), 'BLOB');
  t.expect("typeAffinity('STRING', false)", () => P.typeAffinity('STRING', false), 'NUMERIC');
  t.expect("typeAffinity('LONGTEXT', false)", () => P.typeAffinity('LONGTEXT', false), 'TEXT');
  t.expect("typeAffinity('NCLOB', false)", () => P.typeAffinity('NCLOB', false), 'TEXT');
  t.expect("typeAffinity('LONGBLOB', false)", () => P.typeAffinity('LONGBLOB', false), 'BLOB');
  t.expect("typeAffinity('UNSIGNED REAL', false)", () => P.typeAffinity('UNSIGNED REAL', false), 'REAL');
  t.expect("typeAffinity('BINARY_FLOAT', false)", () => P.typeAffinity('BINARY_FLOAT', false), 'REAL');
  t.expect("typeAffinity('BINARY_DOUBLE', false)", () => P.typeAffinity('BINARY_DOUBLE', false), 'REAL');
});

test('Maiúsculas não importam', (t, P) => {
  t.expect("typeAffinity('varchar(20)', false)", () => P.typeAffinity('varchar(20)', false), 'TEXT');
  t.expect("typeAffinity('Integer', false)", () => P.typeAffinity('Integer', false), 'INTEGER');
  t.expect("typeAffinity('double', false)", () => P.typeAffinity('double', false), 'REAL');
  t.expect("typeAffinity('blob', false)", () => P.typeAffinity('blob', false), 'BLOB');
  t.expect("typeAffinity('decimal', false)", () => P.typeAffinity('decimal', false), 'NUMERIC');
});

test('ANY é NUMERIC sem STRICT e BLOB com ele', (t, P) => {
  t.expect("typeAffinity('ANY', false)", () => P.typeAffinity('ANY', false), 'NUMERIC');
  t.expect("typeAffinity('ANY', true)", () => P.typeAffinity('ANY', true), 'BLOB');
  t.expect("typeAffinity('any', true)", () => P.typeAffinity('any', true), 'BLOB');
  t.expect("typeAffinity('INT', true)", () => P.typeAffinity('INT', true), 'INTEGER');
  t.expect("typeAffinity('INTEGER', true)", () => P.typeAffinity('INTEGER', true), 'INTEGER');
  t.expect("typeAffinity('REAL', true)", () => P.typeAffinity('REAL', true), 'REAL');
  t.expect("typeAffinity('TEXT', true)", () => P.typeAffinity('TEXT', true), 'TEXT');
  t.expect("typeAffinity('BLOB', true)", () => P.typeAffinity('BLOB', true), 'BLOB');
});

test('A afinidade TEXT escreve números como texto', (t, P) => {
  const cases: [Value, Value][] = [
    [42, '42'], [-7, '-7'], [0, '0'], [2.5, '2.5'], [0.1, '0.1'], [1e20, '1.0e+20'], [1e-5, '1.0e-05'],
    ['abc', 'abc'], ['', ''], [null, null],
  ];
  for (const [value, expected] of cases) {
    t.expect(`applyAffinity(${show(value)}, 'TEXT')`, () => P.applyAffinity(value, 'TEXT'), expected);
  }
});

test('As afinidades numéricas leem números de um texto', (t, P) => {
  const cases: [string, number][] = [
    ['42', 42], ['-7', -7], [' 12 ', 12], ['\t3\n', 3], ['+7', 7], ['2.5', 2.5], ['.5', 0.5], ['5.', 5], ['-.5', -0.5],
    ['1e3', 1000], ['1E-2', 0.01], ['0012', 12], ['1e+3', 1000], ['1e10', 1e10], ['  12  ', 12], ['-.55', -0.55],
  ];
  for (const affinity of ['INTEGER', 'REAL', 'NUMERIC'] as Affinity[]) {
    for (const [text, expected] of cases) {
      t.expect(`applyAffinity(${JSON.stringify(text)}, '${affinity}')`, () => P.applyAffinity(text, affinity), expected);
    }
  }
});

test('Texto que não é um número decimal continua texto', (t, P) => {
  t.expect("applyAffinity('12', 'NUMERIC'), para comparar", () => P.applyAffinity('12', 'NUMERIC'), 12);
  const texts = ['12abc', 'abc', '0x10', '1e', 'e5', '.', '', '  ', 'Infinity', 'NaN', '1_000', '1 2', '- 5', '--7', '1..2', '1e--7', '1e3e2', '12\u00a0'];
  for (const text of texts) {
    t.expect(`applyAffinity(${JSON.stringify(text)}, 'NUMERIC')`, () => P.applyAffinity(text, 'NUMERIC'), text);
  }
});

test('Um número continua número, e BLOB não converte nada', (t, P) => {
  t.expect("applyAffinity('42', 'INTEGER'), para comparar", () => P.applyAffinity('42', 'INTEGER'), 42);
  t.expect("applyAffinity('42', 'BLOB')", () => P.applyAffinity('42', 'BLOB'), '42');
  t.expect("applyAffinity(' 12 ', 'BLOB')", () => P.applyAffinity(' 12 ', 'BLOB'), ' 12 ');
  t.expect("applyAffinity(42, 'BLOB')", () => P.applyAffinity(42, 'BLOB'), 42);
  t.expect("applyAffinity(2.5, 'INTEGER')", () => P.applyAffinity(2.5, 'INTEGER'), 2.5);
  t.expect("applyAffinity(42, 'REAL')", () => P.applyAffinity(42, 'REAL'), 42);
  t.expect("applyAffinity(-7, 'NUMERIC')", () => P.applyAffinity(-7, 'NUMERIC'), -7);
  for (const affinity of ['INTEGER', 'REAL', 'NUMERIC', 'BLOB'] as Affinity[]) {
    t.expect(`applyAffinity(NULL, '${affinity}')`, () => P.applyAffinity(null, affinity), null);
  }
});

test('Um número em qualquer lado de uma comparação a torna NUMERIC', (t, P) => {
  const cases: [Affinity | null, Affinity | null][] = [
    ['INTEGER', null], [null, 'REAL'], ['NUMERIC', 'NUMERIC'], ['TEXT', 'INTEGER'], ['BLOB', 'REAL'], ['REAL', 'TEXT'],
  ];
  for (const [left, right] of cases) {
    t.expect(`compareAffinity(${show(left)}, ${show(right)})`, () => P.compareAffinity(left, right), 'NUMERIC');
  }
});

test('TEXT contra um valor o converte; duas colunas de texto, não', (t, P) => {
  const cases: [Affinity | null, Affinity | null, Affinity | null][] = [
    ['TEXT', null, 'TEXT'], [null, 'TEXT', 'TEXT'], ['TEXT', 'TEXT', null], ['TEXT', 'BLOB', null], ['BLOB', 'TEXT', null],
    ['BLOB', null, null], [null, 'BLOB', null], ['BLOB', 'BLOB', null], [null, null, null],
  ];
  for (const [left, right, expected] of cases) {
    t.expect(`compareAffinity(${show(left)}, ${show(right)})`, () => P.compareAffinity(left, right), expected);
  }
});

test('Sem STRICT, uma coluna converte o que dá e guarda o resto', (t, P) => {
  const reading = table('reading', 'id INTEGER PRIMARY KEY, at INTEGER, temp REAL, label TEXT, raw, price DECIMAL(10, 2)', false);
  stores(t, P, reading, 'at', '12', 12);
  stores(t, P, reading, 'at', 'noon', 'noon');
  stores(t, P, reading, 'temp', '21.5', 21.5);
  stores(t, P, reading, 'temp', 'n/a', 'n/a');
  stores(t, P, reading, 'label', 7, '7');
  stores(t, P, reading, 'label', 7.5, '7.5');
  stores(t, P, reading, 'raw', '7', '7');
  stores(t, P, reading, 'raw', 7, 7);
  stores(t, P, reading, 'price', '3.50', 3.5);
  stores(t, P, reading, 'price', 'free', 'free');
  stores(t, P, reading, 'at', null, null);
});

test('O rowid precisa ser inteiro', (t, P) => {
  const loose = table('reading', 'id INTEGER PRIMARY KEY, at INTEGER', false);
  stores(t, P, loose, 'id', '5', 5);
  stores(t, P, loose, 'id', ' 8 ', 8);
  stores(t, P, loose, 'id', '6.0', 6);
  stores(t, P, loose, 'id', 9, 9);
  stores(t, P, loose, 'id', null, null);
  refuses(t, P, loose, 'id', 'x', 'datatype mismatch');
  refuses(t, P, loose, 'id', 1.5, 'datatype mismatch');
  refuses(t, P, loose, 'id', '2.5', 'datatype mismatch');
  const tight = table('tight', 'id INTEGER PRIMARY KEY, at INTEGER', true);
  stores(t, P, tight, 'id', '3', 3);
  refuses(t, P, tight, 'id', 'x', 'datatype mismatch');
});

// O sqlite3 tem inteiros de 64 bits e aceita estes; os números do curso são os do JavaScript, exatos só até 2^53 - 1.
test('Além de 2^53 - 1, um inteiro deixa de ser seguro', (t, P) => {
  const loose = table('reading', 'id INTEGER PRIMARY KEY, at INTEGER', false);
  stores(t, P, loose, 'id', 9007199254740991, 9007199254740991);
  refuses(t, P, loose, 'id', 9007199254740992, 'datatype mismatch');
  refuses(t, P, loose, 'id', '-9007199254740992', 'datatype mismatch');
  const tight = table('tight', 'id INTEGER PRIMARY KEY, n INT, i INTEGER, r REAL, b BLOB', true);
  stores(t, P, tight, 'i', '9007199254740991', 9007199254740991);
  refuses(t, P, tight, 'i', 9007199254740992, 'cannot store REAL value in INTEGER column tight.i');
  refuses(t, P, tight, 'n', '1e20', 'cannot store REAL value in INT column tight.n');
  stores(t, P, tight, 'r', 9007199254740992, 9007199254740992);
});

test('O STRICT converte primeiro, depois confere a classe', (t, P) => {
  const tight = table('tight', 'id INTEGER PRIMARY KEY, n INT, i INTEGER, r REAL, t TEXT, a ANY, b BLOB', true);
  stores(t, P, tight, 'n', '42', 42);
  stores(t, P, tight, 'i', ' 7 ', 7);
  stores(t, P, tight, 'r', 3, 3);
  stores(t, P, tight, 'r', '2.5', 2.5);
  stores(t, P, tight, 't', 42, '42');
  stores(t, P, tight, 't', 2.5, '2.5');
  stores(t, P, tight, 'a', '42', '42');
  stores(t, P, tight, 'a', 42, 42);
  for (const column of ['n', 'i', 'r', 't', 'a', 'b']) stores(t, P, tight, column, null, null);
});

test('O STRICT recusa o que ainda não cabe', (t, P) => {
  const tight = table('tight', 'id INTEGER PRIMARY KEY, n INT, i INTEGER, r REAL, t TEXT, a ANY, b BLOB', true);
  refuses(t, P, tight, 'n', 'x', 'cannot store TEXT value in INT column tight.n');
  refuses(t, P, tight, 'i', 1.5, 'cannot store REAL value in INTEGER column tight.i');
  refuses(t, P, tight, 'i', '1.5', 'cannot store REAL value in INTEGER column tight.i');
  refuses(t, P, tight, 'r', 'n/a', 'cannot store TEXT value in REAL column tight.r');
  refuses(t, P, tight, 'b', 1, 'cannot store INT value in BLOB column tight.b');
  refuses(t, P, tight, 'b', 2.5, 'cannot store REAL value in BLOB column tight.b');
  refuses(t, P, tight, 'b', 'x', 'cannot store TEXT value in BLOB column tight.b');
});

test('A mensagem diz o tipo em maiúsculas', (t, P) => {
  const lower = table('lower', 'n integer, r real, s text', true);
  stores(t, P, lower, 'n', '5', 5);
  stores(t, P, lower, 's', 5, '5');
  refuses(t, P, lower, 'n', 'five', 'cannot store TEXT value in INTEGER column lower.n');
  refuses(t, P, lower, 'r', 'x', 'cannot store TEXT value in REAL column lower.r');
});
