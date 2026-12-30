// Testes da página. Cada teste dá à página um Uint8Array só dela e lê o resultado direto desses
// bytes. A figura acima dos passos também sai dos bytes, nunca da página.

// As quatro áreas da página, em bytes, lidas dos dados crus.
function areas(number: number, data: Uint8Array) {
  const start = number === 1 ? 100 : 0;
  const header = data[start] === 5 || data[start] === 2 ? 12 : 8;
  const pointers = 2 * getU16(data, start + 3);
  const content = getU16(data, start + 5);
  const cells = content === 0 ? 0 : PAGE_SIZE - content;
  const damaged = number === 1 && utf8Decode(data.slice(0, 15)) !== 'SQLite format 3';
  return { start, header, pointers, free: PAGE_SIZE - start - header - pointers - cells, cells, damaged };
}

// Uma célula de folha de tabela: tamanho do payload, rowid, depois um registro com uma coluna de texto de `size` letras.
function rowCell(P: TestPieces, rowid: number, size: number): Uint8Array {
  const record = P.encodeRecord(['x'.repeat(size)]);
  const cell = new Uint8Array(P.varintLength(record.length) + P.varintLength(rowid) + record.length);
  let at = P.putVarint(cell, 0, record.length);
  at += P.putVarint(cell, at, rowid);
  cell.set(record, at);
  return cell;
}

// O rowid de uma célula de folha de tabela.
function rowidOf(P: TestPieces, cell: Uint8Array): number {
  return P.getVarint(cell, P.getVarint(cell, 0).size).value;
}

function hex(bytes: Uint8Array): string {
  return [...bytes].map(b => b.toString(16).padStart(2, '0')).join(' ');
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

interface Fixture {
  page: Page;
  data: Uint8Array;
  snap: () => ReturnType<typeof areas>;
}

function open(t: TestContext, P: TestPieces, number: number, kind: number, data = new Uint8Array(PAGE_SIZE)): Fixture {
  const f = { data, snap: () => areas(number, data) } as Fixture;
  t.do(`page = new Page(${number}, data); page.init(${kind})`, () => {
    f.page = new P.Page(number, data);
    f.page.init(kind);
  }, f.snap);
  return f;
}

function insert(t: TestContext, f: Fixture, i: number, cell: Uint8Array, label = `célula de ${cell.length} bytes`): boolean {
  let ok = false;
  t.do(`insertCell(${i}, ${label})`, () => { ok = f.page.insertCell(i, cell); }, f.snap);
  return ok;
}

// O espaço livre num pedaço só: tudo o que não é cabeçalho, ponteiros ou células.
function compact(start: number, header: number, cells: Uint8Array[]): number {
  return PAGE_SIZE - start - header - cells.reduce((sum, c) => sum + c.length + 2, 0);
}

test('init escreve o cabeçalho de uma folha vazia', (t, P) => {
  const f = open(t, P, 2, 13, new Uint8Array(PAGE_SIZE).fill(0xee));
  t.expect('data[0], o tipo', () => f.data[0], 13);
  t.expect('data.slice(1, 8)', () => hex(f.data.slice(1, 8)), '00 00 00 00 10 00 00');
  t.expect('kind', () => f.page.kind, 13);
  t.expect('number', () => f.page.number, 2);
  t.expect('isLeaf', () => f.page.isLeaf, true);
  t.expect('isTable', () => f.page.isTable, true);
  t.expect('headerSize', () => f.page.headerSize, 8);
  t.expect('cellCount', () => f.page.cellCount, 0);
  t.expect('freeSpace()', () => f.page.freeSpace(), 4088);
  t.expect('o resto da página é zero', () => f.data.slice(8).every(b => b === 0), true);
});

test('A página 1 começa depois do cabeçalho do arquivo', (t, P) => {
  const data = newFirstPage();
  const f = open(t, P, 1, 13, data);
  t.expect('data.slice(0, 15), intacto', () => utf8Decode(data.slice(0, 15)), 'SQLite format 3');
  t.expect('getU16(data, 16), intacto', () => getU16(data, 16), 4096);
  t.expect('data[100], o tipo', () => data[100], 13);
  t.expect('getU16(data, 105)', () => getU16(data, 105), 4096);
  t.expect('freeSpace()', () => f.page.freeSpace(), 3988);
  const cell = rowCell(P, 1, 10);
  insert(t, f, 0, cell);
  t.expect('getU16(data, 108), o primeiro ponteiro', () => getU16(data, 108), PAGE_SIZE - cell.length);
});

test('Uma página interna tem cabeçalho de 12 bytes e filho da direita', (t, P) => {
  const f = open(t, P, 3, 5);
  t.expect('isLeaf', () => f.page.isLeaf, false);
  t.expect('isTable', () => f.page.isTable, true);
  t.expect('headerSize', () => f.page.headerSize, 12);
  t.expect('freeSpace()', () => f.page.freeSpace(), 4084);
  t.do('rightChild = 70000', () => { f.page.rightChild = 70000; }, f.snap);
  t.expect('data.slice(8, 12)', () => hex(f.data.slice(8, 12)), '00 01 11 70');
  t.expect('rightChild', () => f.page.rightChild, 70000);
});

test('Os quatro tipos de página', (t, P) => {
  const kinds: [number, string, boolean, boolean, number][] = [
    [13, 'folha de tabela', true, true, 8],
    [5, 'interna de tabela', false, true, 12],
    [10, 'folha de índice', true, false, 8],
    [2, 'interna de índice', false, false, 12],
  ];
  let number = 2;
  for (const [kind, name, isLeaf, isTable, headerSize] of kinds) {
    const f = open(t, P, number++, kind);
    t.expect(`${name}: [isLeaf, isTable, headerSize]`, () => [f.page.isLeaf, f.page.isTable, f.page.headerSize], [isLeaf, isTable, headerSize]);
    t.expect(`${name}: freeSpace()`, () => f.page.freeSpace(), PAGE_SIZE - headerSize);
  }
});

test('A primeira célula vai bem no fim da página', (t, P) => {
  const f = open(t, P, 2, 13);
  const cell = rowCell(P, 7, 20);
  const ok = insert(t, f, 0, cell);
  t.expect('insertCell(...) devolveu', () => ok, true);
  t.expect('cellCount', () => f.page.cellCount, 1);
  t.expect('getU16(data, 8), o ponteiro', () => getU16(f.data, 8), PAGE_SIZE - cell.length);
  t.expect('getU16(data, 5), onde as células começam', () => getU16(f.data, 5), PAGE_SIZE - cell.length);
  t.expect('os bytes da célula no fim', () => hex(f.data.slice(PAGE_SIZE - cell.length)), hex(cell));
  t.expect('freeSpace()', () => f.page.freeSpace(), 4088 - cell.length - 2);
  t.expect('cell(0)', () => hex(f.page.cell(0)), hex(cell));
});

test('Os ponteiros guardam a ordem, as células vão onde há lugar', (t, P) => {
  const f = open(t, P, 2, 13);
  insert(t, f, 0, rowCell(P, 10, 30), 'rowid 10');
  insert(t, f, 1, rowCell(P, 30, 5), 'rowid 30');
  insert(t, f, 1, rowCell(P, 20, 12), 'rowid 20');
  insert(t, f, 0, rowCell(P, 5, 1), 'rowid 5');
  t.expect('rowids de cell(0) a cell(3)', () => [0, 1, 2, 3].map(i => rowidOf(P, f.page.cell(i))), [5, 10, 20, 30]);
  t.expect('a célula mais nova é a mais baixa na página', () => getU16(f.data, 8), getU16(f.data, 5));
});

test('cell(i) sabe o tamanho de todo tipo de célula', (t, P) => {
  const record = P.encodeRecord(['key', 42]);
  const cases: [number, string, Uint8Array][] = [];
  const leaf = rowCell(P, 300, 7);
  cases.push([13, 'folha de tabela', leaf]);
  const interior = Uint8Array.from([0, 0, 0, 9, 0x82, 0x2c]);
  cases.push([5, 'interna de tabela', interior]);
  const indexLeaf = new Uint8Array(1 + record.length);
  indexLeaf[0] = record.length;
  indexLeaf.set(record, 1);
  cases.push([10, 'folha de índice', indexLeaf]);
  const indexInterior = new Uint8Array(5 + record.length);
  indexInterior.set([0, 0, 0, 12, record.length]);
  indexInterior.set(record, 5);
  cases.push([2, 'interna de índice', indexInterior]);
  // Uma chave de 200 letras: o tamanho do payload passa de 127 e ocupa 2 bytes de varint.
  const long = P.encodeRecord(['k'.repeat(200), 42]);
  const longLeaf = new Uint8Array(2 + long.length);
  P.putVarint(longLeaf, 0, long.length);
  longLeaf.set(long, 2);
  cases.push([10, 'folha de índice, chave longa', longLeaf]);
  const longInterior = new Uint8Array(6 + long.length);
  longInterior.set([0, 0, 0, 12]);
  P.putVarint(longInterior, 4, long.length);
  longInterior.set(long, 6);
  cases.push([2, 'interna de índice, chave longa', longInterior]);
  let number = 2;
  for (const [kind, name, cell] of cases) {
    const f = open(t, P, number++, kind);
    insert(t, f, 0, cell, 'célula ' + name);
    insert(t, f, 1, cell, 'célula ' + name);
    t.expect(`${name}: cell(1)`, () => hex(f.page.cell(1)), hex(cell));
  }
});

test('Uma célula sem lugar para o ponteiro é recusada, e nada muda', (t, P) => {
  const f = open(t, P, 2, 13);
  insert(t, f, 0, rowCell(P, 1, 3000));
  const free = areas(2, f.data).free;
  const before = hex(f.data);
  // Uma célula de free - 1 bytes cabe, mas o ponteiro de 2 bytes dela não.
  const big = rowCell(P, 2, free - 1 - 6);
  t.expect(`a célula tem free - 1 = ${free - 1} bytes`, () => big.length, free - 1);
  const ok = insert(t, f, 1, big);
  t.expect('insertCell(...) devolveu', () => ok, false);
  t.expect('os bytes da página não mudaram', () => hex(f.data) === before, true);
  t.expect('cellCount', () => f.page.cellCount, 1);
});

test('Uma página enche até o último byte', (t, P) => {
  const f = open(t, P, 2, 13);
  const a = rowCell(P, 1, 2000);
  insert(t, f, 0, a);
  const rest = areas(2, f.data).free - 2;
  const b = rowCell(P, 2, rest - 6);
  t.expect(`a segunda célula tem exatamente os ${rest} bytes que sobram`, () => b.length, rest);
  const ok = insert(t, f, 1, b);
  t.expect('insertCell(...) devolveu', () => ok, true);
  t.expect('freeSpace()', () => f.page.freeSpace(), 0);
  t.expect('cell(0)', () => rowidOf(P, f.page.cell(0)), 1);
  t.expect('cell(1)', () => rowidOf(P, f.page.cell(1)), 2);
});

test('removeCell fecha o buraco', (t, P) => {
  const f = open(t, P, 2, 13);
  const cells = [5, 40, 12, 300, 1].map((size, i) => rowCell(P, i + 1, size));
  cells.forEach((cell, i) => insert(t, f, i, cell, `rowid ${i + 1}`));
  t.do('removeCell(2)', () => f.page.removeCell(2), f.snap);
  const left = [cells[0], cells[1], cells[3], cells[4]];
  t.expect('cellCount', () => f.page.cellCount, 4);
  t.expect('rowids', () => [0, 1, 2, 3].map(i => rowidOf(P, f.page.cell(i))), [1, 2, 4, 5]);
  t.expect('freeSpace(), tudo num pedaço só', () => f.page.freeSpace(), compact(0, 8, left));
  t.expect('getU16(data, 5), células juntas no fim', () => getU16(f.data, 5), PAGE_SIZE - left.reduce((s, c) => s + c.length, 0));
  t.do('removeCell(0)', () => f.page.removeCell(0), f.snap);
  t.do('removeCell(2)', () => f.page.removeCell(2), f.snap);
  t.expect('rowids', () => [0, 1].map(i => rowidOf(P, f.page.cell(i))), [2, 4]);
  t.expect('freeSpace()', () => f.page.freeSpace(), compact(0, 8, [cells[1], cells[3]]));
  t.expect('o espaço livre voltou a ser só zeros', () => f.data.subarray(8 + 2 * 2, getU16(f.data, 5)).every(b => b === 0), true);
  const alone = open(t, P, 3, 13);
  insert(t, alone, 0, cells[0]);
  t.do('removeCell(0)', () => alone.page.removeCell(0), alone.snap);
  t.expect('depois do cabeçalho, uma folha sem células é só zeros', () => alone.data.subarray(8).every(b => b === 0), true);
});

test('cells() e rewrite() mantêm o tipo e o filho da direita', (t, P) => {
  const f = open(t, P, 6, 5);
  t.do('rightChild = 99', () => { f.page.rightChild = 99; }, f.snap);
  const a = Uint8Array.from([0, 0, 0, 7, 10]);
  const b = Uint8Array.from([0, 0, 0, 8, 0x81, 0x00]);
  t.do('rewrite([filho 7 chave 10, filho 8 chave 128])', () => f.page.rewrite([a, b]), f.snap);
  t.expect('kind', () => f.page.kind, 5);
  t.expect('rightChild', () => f.page.rightChild, 99);
  t.expect('cells()', () => f.page.cells().map(hex), [hex(a), hex(b)]);
  t.expect('freeSpace()', () => f.page.freeSpace(), compact(0, 12, [a, b]));
  t.do('cells()[0][3] = 0', () => { f.page.cells()[0][3] = 0; }, f.snap);
  t.expect('cells() entrega cópias', () => hex(f.page.cell(0)), hex(a));
});

test('Posições fora do intervalo lançam erro', (t, P) => {
  const f = open(t, P, 2, 13);
  insert(t, f, 0, rowCell(P, 1, 4));
  t.expect('cell(1) lança erro', () => throws(() => f.page.cell(1)), true);
  t.expect('cell(-1) lança erro', () => throws(() => f.page.cell(-1)), true);
  t.expect('insertCell(2, célula) lança erro', () => throws(() => f.page.insertCell(2, rowCell(P, 2, 4))), true);
  t.expect('insertCell(-1, célula) lança erro', () => throws(() => f.page.insertCell(-1, rowCell(P, 2, 4))), true);
  t.expect('removeCell(1) lança erro', () => throws(() => f.page.removeCell(1)), true);
  t.expect('removeCell(-1) lança erro', () => throws(() => f.page.removeCell(-1)), true);
  const low = open(t, P, 3, 13);
  insert(t, low, 0, rowCell(P, 1, 242));
  t.expect('cell(-1) lança erro, com as células começando no byte 3848', () => throws(() => low.page.cell(-1)), true);
  t.expect('cellCount', () => f.page.cellCount, 1);
});

test('rewrite recusa células que não cabem', (t, P) => {
  const f = open(t, P, 2, 13);
  const half = rowCell(P, 1, 2032);
  t.expect('duas células de 2.038 bytes, com os ponteiros, ocupam 4.080 dos 4.088', () => 2 * (half.length + 2), 4080);
  t.do('rewrite([as duas])', () => f.page.rewrite([half, rowCell(P, 2, 2032)]), f.snap);
  t.expect('freeSpace()', () => f.page.freeSpace(), 8);
  let error = '';
  t.do('rewrite([as duas, mais uma de 8 bytes])', () => {
    try {
      f.page.rewrite([half, rowCell(P, 2, 2032), rowCell(P, 3, 4)]);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      error = (e as Error).name;
    }
  });
  t.expect('o erro', () => error, 'RangeError');
});

test('Uma célula só tem tamanho numa página de árvore', (t, P) => {
  // Uma página que não é de nenhum dos quatro tipos, como um tronco da lista de livres.
  const data = new Uint8Array(PAGE_SIZE);
  data[0] = 7;
  putU16(data, 3, 1);
  putU16(data, 12, 4000);
  let page!: Page;
  t.do('page = new Page(2, data), com o tipo 7 no byte 0', () => { page = new P.Page(2, data); });
  t.expect('cellCount', () => page.cellCount, 1);
  t.expect('cell(0) lança erro', () => throws(() => page.cell(0)), true);
});

test('Uma página lê os bytes que recebe', (t, P) => {
  // Uma folha montada à mão: duas células, rowids 1 e 2, a segunda escrita mais abaixo na página.
  const data = new Uint8Array(PAGE_SIZE);
  const one = rowCell(P, 1, 3);
  const two = rowCell(P, 2, 4);
  data[0] = 13;
  putU16(data, 3, 2);
  putU16(data, 5, PAGE_SIZE - one.length - two.length);
  putU16(data, 8, PAGE_SIZE - one.length);
  putU16(data, 10, PAGE_SIZE - one.length - two.length);
  data.set(one, PAGE_SIZE - one.length);
  data.set(two, PAGE_SIZE - one.length - two.length);
  let page!: Page;
  t.do('page = new Page(2, data), sem init', () => { page = new P.Page(2, data); }, () => areas(2, data));
  t.expect('cellCount', () => page.cellCount, 2);
  t.expect('cell(1)', () => hex(page.cell(1)), hex(two));
  t.expect('freeSpace()', () => page.freeSpace(), 4088 - 4 - one.length - two.length);
  const three = rowCell(P, 3, 5);
  t.do('insertCell(2, rowid 3)', () => { page.insertCell(2, three); }, () => areas(2, data));
  t.expect('getU16(data, 12), o ponteiro novo', () => getU16(data, 12), PAGE_SIZE - one.length - two.length - three.length);
});

test('O tamanho da célula está nela, e o começo da área, no cabeçalho', (t, P) => {
  // O SQLite deixa um vão onde uma linha saiu. Aqui, 20 bytes entre as duas células, e 30 abaixo delas.
  const data = new Uint8Array(PAGE_SIZE);
  const one = rowCell(P, 1, 3);
  const two = rowCell(P, 2, 4);
  const three = rowCell(P, 3, 5);
  const low = PAGE_SIZE - one.length - 20 - two.length;
  data[0] = 13;
  putU16(data, 3, 2);
  putU16(data, 5, low - 30);
  putU16(data, 8, PAGE_SIZE - one.length);
  putU16(data, 10, low);
  data.set(one, PAGE_SIZE - one.length);
  data.set(two, low);
  let page!: Page;
  t.do('page = new Page(2, data), com dois vãos entre as células', () => { page = new P.Page(2, data); }, () => areas(2, data));
  t.expect('cell(1)', () => hex(page.cell(1)), hex(two));
  t.expect('freeSpace()', () => page.freeSpace(), low - 30 - 8 - 4);
  t.do('insertCell(2, rowid 3)', () => { page.insertCell(2, three); }, () => areas(2, data));
  t.expect('getU16(data, 12): a célula nova acaba onde a área começava', () => getU16(data, 12), low - 30 - three.length);
});

test('Dois objetos Page sobre os mesmos bytes dizem o mesmo', (t, P) => {
  const { page, data, snap } = open(t, P, 2, 13);
  let other!: Page;
  t.do('other = new Page(2, data)', () => { other = new P.Page(2, data); }, snap);
  t.expect('other.cellCount', () => other.cellCount, 0);
  t.do('page.insertCell(0, rowid 1)', () => { page.insertCell(0, rowCell(P, 1, 3)); }, snap);
  t.expect('other.cellCount', () => other.cellCount, 1);
  t.expect('other.freeSpace()', () => other.freeSpace(), page.freeSpace());
  t.do('other.init(5)', () => other.init(5), snap);
  t.expect('page.kind', () => page.kind, 5);
  t.expect('page.cellCount', () => page.cellCount, 0);
  t.expect('page.headerSize', () => page.headerSize, 12);
});

test('Muitas inserções e remoções deixam a página inteira', (t, P) => {
  let seed = 7;
  const random = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
  const f = open(t, P, 2, 13);
  const model: Uint8Array[] = [];
  let refused = 0;
  t.do('400 inserções e remoções sorteadas', () => {
    for (let step = 0; step < 400; step++) {
      if (model.length > 0 && random() < 0.4) {
        const i = Math.floor(random() * model.length);
        f.page.removeCell(i);
        model.splice(i, 1);
      } else {
        const i = Math.floor(random() * (model.length + 1));
        const cell = rowCell(P, step, Math.floor(random() * 200));
        if (f.page.insertCell(i, cell)) model.splice(i, 0, cell);
        else refused++;
      }
    }
  }, f.snap);
  t.expect('algumas inserções foram recusadas (a página encheu)', () => refused > 0, true);
  t.expect('cellCount', () => f.page.cellCount, model.length);
  t.expect('todas as células, em ordem', () => f.page.cells().map(hex).join('|') === model.map(hex).join('|'), true);
  t.expect('freeSpace(), tudo num pedaço só', () => f.page.freeSpace(), compact(0, 8, model));
});
