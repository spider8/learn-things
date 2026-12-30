// Page tests. Every test gives the page a Uint8Array of its own and reads the result straight
// from those bytes. The picture above the steps comes from the bytes too, never from the page.

// The four areas of the page, in bytes, read from the raw data.
function areas(number: number, data: Uint8Array) {
  const start = number === 1 ? 100 : 0;
  const header = data[start] === 5 || data[start] === 2 ? 12 : 8;
  const pointers = 2 * getU16(data, start + 3);
  const content = getU16(data, start + 5);
  const cells = content === 0 ? 0 : PAGE_SIZE - content;
  const damaged = number === 1 && utf8Decode(data.slice(0, 15)) !== 'SQLite format 3';
  return { start, header, pointers, free: PAGE_SIZE - start - header - pointers - cells, cells, damaged };
}

// A table leaf cell: payload size, rowid, then a record with one text column of `size` letters.
function rowCell(P: TestPieces, rowid: number, size: number): Uint8Array {
  const record = P.encodeRecord(['x'.repeat(size)]);
  const cell = new Uint8Array(P.varintLength(record.length) + P.varintLength(rowid) + record.length);
  let at = P.putVarint(cell, 0, record.length);
  at += P.putVarint(cell, at, rowid);
  cell.set(record, at);
  return cell;
}

// The rowid of a table leaf cell.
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

function insert(t: TestContext, f: Fixture, i: number, cell: Uint8Array, label = `${cell.length}-byte cell`): boolean {
  let ok = false;
  t.do(`insertCell(${i}, ${label})`, () => { ok = f.page.insertCell(i, cell); }, f.snap);
  return ok;
}

// Free space in one piece: everything that is not header, pointers or cells.
function compact(start: number, header: number, cells: Uint8Array[]): number {
  return PAGE_SIZE - start - header - cells.reduce((sum, c) => sum + c.length + 2, 0);
}

test('init writes the header of an empty leaf', (t, P) => {
  const f = open(t, P, 2, 13, new Uint8Array(PAGE_SIZE).fill(0xee));
  t.expect('data[0], the kind', () => f.data[0], 13);
  t.expect('data.slice(1, 8)', () => hex(f.data.slice(1, 8)), '00 00 00 00 10 00 00');
  t.expect('kind', () => f.page.kind, 13);
  t.expect('number', () => f.page.number, 2);
  t.expect('isLeaf', () => f.page.isLeaf, true);
  t.expect('isTable', () => f.page.isTable, true);
  t.expect('headerSize', () => f.page.headerSize, 8);
  t.expect('cellCount', () => f.page.cellCount, 0);
  t.expect('freeSpace()', () => f.page.freeSpace(), 4088);
  t.expect('the rest of the page is zero', () => f.data.slice(8).every(b => b === 0), true);
});

test('Page 1 starts after the file header', (t, P) => {
  const data = newFirstPage();
  const f = open(t, P, 1, 13, data);
  t.expect('data.slice(0, 15), untouched', () => utf8Decode(data.slice(0, 15)), 'SQLite format 3');
  t.expect('getU16(data, 16), untouched', () => getU16(data, 16), 4096);
  t.expect('data[100], the kind', () => data[100], 13);
  t.expect('getU16(data, 105)', () => getU16(data, 105), 4096);
  t.expect('freeSpace()', () => f.page.freeSpace(), 3988);
  const cell = rowCell(P, 1, 10);
  insert(t, f, 0, cell);
  t.expect('getU16(data, 108), the first pointer', () => getU16(data, 108), PAGE_SIZE - cell.length);
});

test('An interior page has a 12-byte header and a right child', (t, P) => {
  const f = open(t, P, 3, 5);
  t.expect('isLeaf', () => f.page.isLeaf, false);
  t.expect('isTable', () => f.page.isTable, true);
  t.expect('headerSize', () => f.page.headerSize, 12);
  t.expect('freeSpace()', () => f.page.freeSpace(), 4084);
  t.do('rightChild = 70000', () => { f.page.rightChild = 70000; }, f.snap);
  t.expect('data.slice(8, 12)', () => hex(f.data.slice(8, 12)), '00 01 11 70');
  t.expect('rightChild', () => f.page.rightChild, 70000);
});

test('The four kinds of page', (t, P) => {
  const kinds: [number, string, boolean, boolean, number][] = [
    [13, 'table leaf', true, true, 8],
    [5, 'table interior', false, true, 12],
    [10, 'index leaf', true, false, 8],
    [2, 'index interior', false, false, 12],
  ];
  let number = 2;
  for (const [kind, name, isLeaf, isTable, headerSize] of kinds) {
    const f = open(t, P, number++, kind);
    t.expect(`${name}: [isLeaf, isTable, headerSize]`, () => [f.page.isLeaf, f.page.isTable, f.page.headerSize], [isLeaf, isTable, headerSize]);
    t.expect(`${name}: freeSpace()`, () => f.page.freeSpace(), PAGE_SIZE - headerSize);
  }
});

test('The first cell goes at the very end of the page', (t, P) => {
  const f = open(t, P, 2, 13);
  const cell = rowCell(P, 7, 20);
  const ok = insert(t, f, 0, cell);
  t.expect('insertCell(...) returned', () => ok, true);
  t.expect('cellCount', () => f.page.cellCount, 1);
  t.expect('getU16(data, 8), the pointer', () => getU16(f.data, 8), PAGE_SIZE - cell.length);
  t.expect('getU16(data, 5), where the cells start', () => getU16(f.data, 5), PAGE_SIZE - cell.length);
  t.expect('the cell bytes at the end', () => hex(f.data.slice(PAGE_SIZE - cell.length)), hex(cell));
  t.expect('freeSpace()', () => f.page.freeSpace(), 4088 - cell.length - 2);
  t.expect('cell(0)', () => hex(f.page.cell(0)), hex(cell));
});

test('Pointers keep the order, cells go wherever there is room', (t, P) => {
  const f = open(t, P, 2, 13);
  insert(t, f, 0, rowCell(P, 10, 30), 'rowid 10');
  insert(t, f, 1, rowCell(P, 30, 5), 'rowid 30');
  insert(t, f, 1, rowCell(P, 20, 12), 'rowid 20');
  insert(t, f, 0, rowCell(P, 5, 1), 'rowid 5');
  t.expect('rowids of cell(0) to cell(3)', () => [0, 1, 2, 3].map(i => rowidOf(P, f.page.cell(i))), [5, 10, 20, 30]);
  t.expect('the newest cell is the lowest in the page', () => getU16(f.data, 8), getU16(f.data, 5));
});

test('cell(i) knows the size of every kind of cell', (t, P) => {
  const record = P.encodeRecord(['key', 42]);
  const cases: [number, string, Uint8Array][] = [];
  const leaf = rowCell(P, 300, 7);
  cases.push([13, 'table leaf', leaf]);
  const interior = Uint8Array.from([0, 0, 0, 9, 0x82, 0x2c]);
  cases.push([5, 'table interior', interior]);
  const indexLeaf = new Uint8Array(1 + record.length);
  indexLeaf[0] = record.length;
  indexLeaf.set(record, 1);
  cases.push([10, 'index leaf', indexLeaf]);
  const indexInterior = new Uint8Array(5 + record.length);
  indexInterior.set([0, 0, 0, 12, record.length]);
  indexInterior.set(record, 5);
  cases.push([2, 'index interior', indexInterior]);
  // A key of 200 letters: the payload size goes past 127 and takes 2 varint bytes.
  const long = P.encodeRecord(['k'.repeat(200), 42]);
  const longLeaf = new Uint8Array(2 + long.length);
  P.putVarint(longLeaf, 0, long.length);
  longLeaf.set(long, 2);
  cases.push([10, 'index leaf, long key', longLeaf]);
  const longInterior = new Uint8Array(6 + long.length);
  longInterior.set([0, 0, 0, 12]);
  P.putVarint(longInterior, 4, long.length);
  longInterior.set(long, 6);
  cases.push([2, 'index interior, long key', longInterior]);
  let number = 2;
  for (const [kind, name, cell] of cases) {
    const f = open(t, P, number++, kind);
    insert(t, f, 0, cell, name + ' cell');
    insert(t, f, 1, cell, name + ' cell');
    t.expect(`${name}: cell(1)`, () => hex(f.page.cell(1)), hex(cell));
  }
});

test('A cell with no room for its pointer is refused, and nothing changes', (t, P) => {
  const f = open(t, P, 2, 13);
  insert(t, f, 0, rowCell(P, 1, 3000));
  const free = areas(2, f.data).free;
  const before = hex(f.data);
  // A cell of free - 1 bytes fits, but its 2-byte pointer does not.
  const big = rowCell(P, 2, free - 1 - 6);
  t.expect(`the cell has free - 1 = ${free - 1} bytes`, () => big.length, free - 1);
  const ok = insert(t, f, 1, big);
  t.expect('insertCell(...) returned', () => ok, false);
  t.expect('the page bytes did not change', () => hex(f.data) === before, true);
  t.expect('cellCount', () => f.page.cellCount, 1);
});

test('A page fills to the last byte', (t, P) => {
  const f = open(t, P, 2, 13);
  const a = rowCell(P, 1, 2000);
  insert(t, f, 0, a);
  const rest = areas(2, f.data).free - 2;
  const b = rowCell(P, 2, rest - 6);
  t.expect(`the second cell has exactly the ${rest} bytes left`, () => b.length, rest);
  const ok = insert(t, f, 1, b);
  t.expect('insertCell(...) returned', () => ok, true);
  t.expect('freeSpace()', () => f.page.freeSpace(), 0);
  t.expect('cell(0)', () => rowidOf(P, f.page.cell(0)), 1);
  t.expect('cell(1)', () => rowidOf(P, f.page.cell(1)), 2);
});

test('removeCell closes the gap', (t, P) => {
  const f = open(t, P, 2, 13);
  const cells = [5, 40, 12, 300, 1].map((size, i) => rowCell(P, i + 1, size));
  cells.forEach((cell, i) => insert(t, f, i, cell, `rowid ${i + 1}`));
  t.do('removeCell(2)', () => f.page.removeCell(2), f.snap);
  const left = [cells[0], cells[1], cells[3], cells[4]];
  t.expect('cellCount', () => f.page.cellCount, 4);
  t.expect('rowids', () => [0, 1, 2, 3].map(i => rowidOf(P, f.page.cell(i))), [1, 2, 4, 5]);
  t.expect('freeSpace(), all in one piece', () => f.page.freeSpace(), compact(0, 8, left));
  t.expect('getU16(data, 5), cells packed against the end', () => getU16(f.data, 5), PAGE_SIZE - left.reduce((s, c) => s + c.length, 0));
  t.do('removeCell(0)', () => f.page.removeCell(0), f.snap);
  t.do('removeCell(2)', () => f.page.removeCell(2), f.snap);
  t.expect('rowids', () => [0, 1].map(i => rowidOf(P, f.page.cell(i))), [2, 4]);
  t.expect('freeSpace()', () => f.page.freeSpace(), compact(0, 8, [cells[1], cells[3]]));
  t.expect('the free space is all zeros again', () => f.data.subarray(8 + 2 * 2, getU16(f.data, 5)).every(b => b === 0), true);
  const alone = open(t, P, 3, 13);
  insert(t, alone, 0, cells[0]);
  t.do('removeCell(0)', () => alone.page.removeCell(0), alone.snap);
  t.expect('after the header, a leaf with no cells left is all zeros', () => alone.data.subarray(8).every(b => b === 0), true);
});

test('cells() and rewrite() keep the kind and the right child', (t, P) => {
  const f = open(t, P, 6, 5);
  t.do('rightChild = 99', () => { f.page.rightChild = 99; }, f.snap);
  const a = Uint8Array.from([0, 0, 0, 7, 10]);
  const b = Uint8Array.from([0, 0, 0, 8, 0x81, 0x00]);
  t.do('rewrite([child 7 key 10, child 8 key 128])', () => f.page.rewrite([a, b]), f.snap);
  t.expect('kind', () => f.page.kind, 5);
  t.expect('rightChild', () => f.page.rightChild, 99);
  t.expect('cells()', () => f.page.cells().map(hex), [hex(a), hex(b)]);
  t.expect('freeSpace()', () => f.page.freeSpace(), compact(0, 12, [a, b]));
  t.do('cells()[0][3] = 0', () => { f.page.cells()[0][3] = 0; }, f.snap);
  t.expect('cells() hands out copies', () => hex(f.page.cell(0)), hex(a));
});

test('Indices out of range throw', (t, P) => {
  const f = open(t, P, 2, 13);
  insert(t, f, 0, rowCell(P, 1, 4));
  t.expect('cell(1) throws', () => throws(() => f.page.cell(1)), true);
  t.expect('cell(-1) throws', () => throws(() => f.page.cell(-1)), true);
  t.expect('insertCell(2, cell) throws', () => throws(() => f.page.insertCell(2, rowCell(P, 2, 4))), true);
  t.expect('insertCell(-1, cell) throws', () => throws(() => f.page.insertCell(-1, rowCell(P, 2, 4))), true);
  t.expect('removeCell(1) throws', () => throws(() => f.page.removeCell(1)), true);
  t.expect('removeCell(-1) throws', () => throws(() => f.page.removeCell(-1)), true);
  const low = open(t, P, 3, 13);
  insert(t, low, 0, rowCell(P, 1, 242));
  t.expect('cell(-1) throws, with the cells starting at byte 3848', () => throws(() => low.page.cell(-1)), true);
  t.expect('cellCount', () => f.page.cellCount, 1);
});

test('rewrite refuses cells that do not fit', (t, P) => {
  const f = open(t, P, 2, 13);
  const half = rowCell(P, 1, 2032);
  t.expect('two cells of 2,038 bytes, with their pointers, take 4,080 of the 4,088', () => 2 * (half.length + 2), 4080);
  t.do('rewrite([both])', () => f.page.rewrite([half, rowCell(P, 2, 2032)]), f.snap);
  t.expect('freeSpace()', () => f.page.freeSpace(), 8);
  let error = '';
  t.do('rewrite([both, plus one of 8 bytes])', () => {
    try {
      f.page.rewrite([half, rowCell(P, 2, 2032), rowCell(P, 3, 4)]);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      error = (e as Error).name;
    }
  });
  t.expect('the error', () => error, 'RangeError');
});

test('A cell only has a size on a tree page', (t, P) => {
  // A page of none of the four kinds, like a trunk of the free list.
  const data = new Uint8Array(PAGE_SIZE);
  data[0] = 7;
  putU16(data, 3, 1);
  putU16(data, 12, 4000);
  let page!: Page;
  t.do('page = new Page(2, data), with kind 7 in byte 0', () => { page = new P.Page(2, data); });
  t.expect('cellCount', () => page.cellCount, 1);
  t.expect('cell(0) throws', () => throws(() => page.cell(0)), true);
});

test('A page reads the bytes it is given', (t, P) => {
  // A leaf built by hand: two cells, rowids 1 and 2, the second one written lower in the page.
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
  t.do('page = new Page(2, data), no init', () => { page = new P.Page(2, data); }, () => areas(2, data));
  t.expect('cellCount', () => page.cellCount, 2);
  t.expect('cell(1)', () => hex(page.cell(1)), hex(two));
  t.expect('freeSpace()', () => page.freeSpace(), 4088 - 4 - one.length - two.length);
  const three = rowCell(P, 3, 5);
  t.do('insertCell(2, rowid 3)', () => { page.insertCell(2, three); }, () => areas(2, data));
  t.expect('getU16(data, 12), the new pointer', () => getU16(data, 12), PAGE_SIZE - one.length - two.length - three.length);
});

test('The size of a cell is in the cell, and the start of the area in the header', (t, P) => {
  // SQLite leaves a gap where a row was deleted. Here, 20 bytes between the two cells, and 30 below them.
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
  t.do('page = new Page(2, data), with two gaps between the cells', () => { page = new P.Page(2, data); }, () => areas(2, data));
  t.expect('cell(1)', () => hex(page.cell(1)), hex(two));
  t.expect('freeSpace()', () => page.freeSpace(), low - 30 - 8 - 4);
  t.do('insertCell(2, rowid 3)', () => { page.insertCell(2, three); }, () => areas(2, data));
  t.expect('getU16(data, 12): the new cell ends where the area started', () => getU16(data, 12), low - 30 - three.length);
});

test('Two Page objects over the same bytes agree', (t, P) => {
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

test('Many inserts and removes keep the page whole', (t, P) => {
  let seed = 7;
  const random = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
  const f = open(t, P, 2, 13);
  const model: Uint8Array[] = [];
  let refused = 0;
  t.do('400 random inserts and removes', () => {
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
  t.expect('some inserts were refused (the page filled up)', () => refused > 0, true);
  t.expect('cellCount', () => f.page.cellCount, model.length);
  t.expect('every cell, in order', () => f.page.cells().map(hex).join('|') === model.map(hex).join('|'), true);
  t.expect('freeSpace(), all in one piece', () => f.page.freeSpace(), compact(0, 8, model));
});
