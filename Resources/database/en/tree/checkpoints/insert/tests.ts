// insertRow tests. Each table starts as an empty leaf; the rows are read back with the
// reference Cursor, and the shape of the tree straight from the bytes.

// The tree, read straight from the bytes of its pages. The picture above the steps and the
// checks on the shape come from here, never from the piece being tested.

interface TreeNode {
  page: number;
  leaf: boolean;
  index: boolean;
  // A rowid per cell on a table page, a whole key per cell on an index page.
  keys: any[];
  children: number[];
}

function readNode(pager: Pager, n: number): TreeNode {
  const data = pager.page(n).data;
  const start = n === 1 ? 100 : 0;
  const kind = data[start];
  if (kind !== 13 && kind !== 5 && kind !== 10 && kind !== 2) throw new Error(`page ${n} is not a b-tree page (kind ${kind})`);
  const leaf = kind === 13 || kind === 10;
  const index = kind === 10 || kind === 2;
  const keys: any[] = [];
  const children: number[] = [];
  const count = getU16(data, start + 3);
  for (let i = 0; i < count; i++) {
    const at = getU16(data, start + (leaf ? 8 : 12) + 2 * i);
    const body = leaf ? at : at + 4;
    if (!leaf) children.push(getU32(data, at));
    if (index) {
      const size = getVarint(data, body);
      keys.push(decodeRecord(data.subarray(body + size.size, body + size.size + size.value)));
    } else if (leaf) {
      keys.push(getVarint(data, body + getVarint(data, body).size).value);
    } else {
      keys.push(getVarint(data, body).value);
    }
  }
  if (!leaf) children.push(getU32(data, start + 8));
  return { page: n, leaf, index, keys, children };
}

function label(key: any): string {
  const v = Array.isArray(key) ? key[0] : key;
  if (v === null || v === undefined) return 'NULL';
  if (typeof v === 'number') return String(v);
  return v.length > 8 ? v.slice(0, 7) + '…' : v;
}

// One level per depth, from the root down: at most 4 levels and 16 pages per level.
function shot(pager: Pager, root: number) {
  const levels: object[][] = [];
  let row = [root];
  while (row.length > 0 && levels.length < 4) {
    const next: number[] = [];
    levels.push(row.slice(0, 16).map(n => {
      const node = readNode(pager, n);
      next.push(...node.children);
      const keys = node.leaf
        ? (node.keys.length > 1 ? [node.keys[0], node.keys[node.keys.length - 1]] : node.keys).map(label)
        : node.keys.slice(0, 8).map(label).concat(node.keys.length > 8 ? ['…'] : []);
      return node.index ? { page: n, leaf: node.leaf, keys, index: true } : { page: n, leaf: node.leaf, keys };
    }));
    row = next;
  }
  return { levels };
}

interface Shape {
  // Table: every rowid in order. Index: every key in order, interior entries included.
  keys: any[];
  // The depth of every leaf, without repeats.
  depths: number[];
  // Every page of the tree, the root included.
  pages: number;
  // What is wrong with the shape, empty when nothing is.
  problems: string[];
}

// Walks the whole tree from the bytes, in key order, and notes what breaks the rules: a page
// seen twice, an empty page under the root, a key out of place.
function shape(pager: Pager, root: number, compare: (a: any, b: any) => number = (a, b) => a - b): Shape {
  const out: Shape = { keys: [], depths: [], pages: 0, problems: [] };
  const seen = new Set<number>();
  const visit = (n: number, depth: number, low: any, high: any): void => {
    if (seen.has(n)) {
      out.problems.push(`page ${n} is in the tree twice`);
      return;
    }
    if (seen.size > 5000 || n < 1 || n > pager.pageCount) {
      out.problems.push(`page ${n} cannot be in the tree`);
      return;
    }
    seen.add(n);
    const node = readNode(pager, n);
    if (node.keys.length === 0 && n !== root) out.problems.push(`page ${n} is empty`);
    const inRange = (k: any) => (low === undefined || compare(k, low) > 0) && (high === undefined || compare(k, high) <= 0);
    const check = (k: any) => {
      if (!inRange(k)) out.problems.push(`page ${n}: key ${label(k)} is outside its parent's range`);
    };
    for (let i = 1; i < node.keys.length; i++) {
      if (compare(node.keys[i - 1], node.keys[i]) >= 0) out.problems.push(`page ${n}: keys out of order`);
    }
    if (node.leaf) {
      if (!out.depths.includes(depth)) out.depths.push(depth);
      node.keys.forEach(k => { check(k); out.keys.push(k); });
      return;
    }
    let from = low;
    node.keys.forEach((k, i) => {
      check(k);
      visit(node.children[i], depth + 1, from, k);
      if (node.index) out.keys.push(k);
      from = k;
    });
    visit(node.children[node.children.length - 1], depth + 1, from, high);
  };
  visit(root, 0, undefined, undefined);
  out.pages = seen.size;
  return out;
}

// The first and last rows of a table and how many there are, for a short label.
function span(keys: any[]): string {
  return keys.length === 0 ? 'none' : `${keys.length} (${label(keys[0])} … ${label(keys[keys.length - 1])})`;
}

// The same pseudo-random sequence on every run.
function seeded(seed: number): () => number {
  return () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
}

function shuffle<T>(items: T[], random: () => number): T[] {
  for (let i = items.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [items[i], items[j]] = [items[j], items[i]];
  }
  return items;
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

// The number of free pages, from the file header in page 1.
function freePages(pager: Pager): number {
  return getU32(pager.page(1).data, Header.FREELIST_COUNT);
}

function empty(t: TestContext, P: TestPieces, capacity = 64): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(new Disk(), capacity), root: 0 };
  t.do('root = allocate(); root.init(13)', () => {
    const page = made.pager.allocate();
    page.init(PageKind.TABLE_LEAF);
    made.root = page.number;
  }, () => shot(made.pager, made.root));
  return made;
}

function insertAll(t: TestContext, P: TestPieces, pager: Pager, root: number, rows: [number, Value[]][], what: string): void {
  t.do(what, () => {
    for (const [id, values] of rows) P.insertRow(pager, root, id, values);
  }, () => shot(pager, root));
}

// Every row, read with the reference cursor: [rowid, values].
function rows(P: TestPieces, pager: Pager, root: number, limit = 5000): [number, Value[]][] {
  const c = new P.Cursor(pager, root);
  const out: [number, Value[]][] = [];
  for (let ok = c.first(); ok && out.length < limit; ok = c.next()) out.push([c.rowid(), c.record()]);
  return out;
}

function same(a: [number, Value[]][], b: [number, Value[]][]): boolean {
  return JSON.stringify(a) === JSON.stringify(b);
}

const range = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => from + i);

function sorted(list: [number, Value[]][]): [number, Value[]][] {
  return list.slice().sort((a, b) => a[0] - b[0]);
}

test('The first row goes into the empty root', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[1, ['ana', 30]]], "insertRow(1, ['ana', 30])");
  t.expect('the rows', () => rows(P, pager, root), [[1, ['ana', 30]]]);
  t.expect('pageCount', () => pager.pageCount, 2);
});

test('Rows come back in rowid order', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[5, ['e']], [1, ['a', null]], [3, [2.5]], [2, []]], 'insertRow 5, 1, 3, 2');
  t.expect('the rows', () => rows(P, pager, root), [[1, ['a', null]], [2, []], [3, [2.5]], [5, ['e']]]);
});

test('A rowid that already exists is refused', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[7, ['first']], [8, ['other']]], 'insertRow 7, 8');
  t.do('flush()', () => pager.flush());
  let message = '';
  t.do("insertRow(7, ['second'])", () => {
    try {
      P.insertRow(pager, root, 7, ['second']);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      message = String((e as Error).message);
    }
  }, () => shot(pager, root));
  t.expect('the error starts with "UNIQUE constraint failed"', () => message.startsWith('UNIQUE constraint failed'), true);
  t.expect('the rows', () => rows(P, pager, root), [[7, ['first']], [8, ['other']]]);
  t.expect('isDirty(root): nothing changed, nothing is dirty', () => pager.isDirty(root), false);
});

test('A row too large for one page is refused', (t, P) => {
  const { pager, root } = empty(t, P);
  // 4,055 letters: a record of 4,058 bytes, a cell of 2 + 1 + 4,058 = 4,061 bytes.
  insertAll(t, P, pager, root, [[1, ['x'.repeat(4055)]]], "insertRow(1, ['x' × 4,055]), a 4,061-byte cell");
  t.do('flush()', () => pager.flush());
  let error = '';
  t.do("insertRow(2, ['x' × 4,056]), a 4,062-byte cell", () => {
    try {
      P.insertRow(pager, root, 2, ['x'.repeat(4056)]);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      error = (e as Error).name;
    }
  }, () => shot(pager, root));
  t.expect('the error', () => error, 'RangeError');
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), [1]);
  t.expect('pageCount', () => pager.pageCount, 2);
  t.expect('isDirty(root): nothing changed, nothing is dirty', () => pager.isDirty(root), false);
});

test('The first split keeps the root on its page', (t, P) => {
  const { pager, root } = empty(t, P);
  const big = (id: number): [number, Value[]] => [id, ['z'.repeat(1000), id]];
  insertAll(t, P, pager, root, [1, 2, 3, 4].map(big), 'insert 4 rows of 1,000 bytes');
  t.expect('the root is still a leaf', () => readNode(pager, root).leaf, true);
  insertAll(t, P, pager, root, [big(5)], 'insert a fifth');
  t.expect('the root page', () => root, 2);
  t.expect('the root is interior (kind 5)', () => pager.page(root).data[0], 5);
  t.expect('the children of the root: the left half on page 3, the right half on page 4', () => readNode(pager, root).children, [3, 4]);
  t.expect('pageCount', () => pager.pageCount, 4);
  t.expect('freeSpace() of the root: 4,084 less one cell of 5 bytes and its pointer', () => pager.page(root).freeSpace(), 4077);
  t.expect('problems', () => shape(pager, root).problems, []);
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), [1, 2, 3, 4, 5]);
});

// Equal rows: a text of 100 letters is a record of 103 bytes and, with a rowid up to 127, a
// cell of 105. With the pointer, 107 bytes per row; 38 of them fit in a leaf.
const even = (id: number): [number, Value[]] => [id, ['s'.repeat(100)]];

test('A full leaf splits at half the bytes', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, range(1, 38).map(even), 'insert rowids 1 to 38, 107 bytes each with the pointer');
  t.expect('the root is still a leaf, with 22 bytes free', () => [readNode(pager, root).leaf, pager.page(root).freeSpace()], [true, 22]);
  insertAll(t, P, pager, root, [even(39)], 'insertRow(39): 39 × 107 = 4,173 bytes, and half is 2,086.5');
  t.expect('pageCount: two new pages', () => pager.pageCount, 4);
  t.expect('page 3: the 20th cell is the one that reaches half (2,140)', () => span(readNode(pager, 3).keys), span(range(1, 20)));
  t.expect('page 4: the rest', () => span(readNode(pager, 4).keys), span(range(21, 39)));
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4], [20]]);
  insertAll(t, P, pager, root, range(40, 59).map(even), 'insert rowids 40 to 59: page 4 fills up and splits');
  t.expect('page 4: keeps the left half', () => span(readNode(pager, 4).keys), span(range(21, 40)));
  t.expect('page 5, new: the right half', () => span(readNode(pager, 5).keys), span(range(41, 59)));
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4, 5], [20, 40]]);
});

test('The cell that lands exactly on half is the last of the left part', (t, P) => {
  const { pager, root } = empty(t, P);
  // 1,200 letters: a record of 1,203 bytes, a cell of 1,206, and 1,208 with the pointer.
  const quarter = (id: number): [number, Value[]] => [id, ['q'.repeat(1200)]];
  insertAll(t, P, pager, root, [1, 2, 3].map(quarter), 'insert rowids 1 to 3, 1,208 bytes each with the pointer');
  insertAll(t, P, pager, root, [quarter(4)], 'insertRow(4): 4 × 1,208 = 4,832 bytes, and half is 2,416, two cells');
  t.expect('pageCount: two new pages', () => pager.pageCount, 4);
  t.expect('page 3: the sum reaches half at the second cell', () => readNode(pager, 3).keys, [1, 2]);
  t.expect('page 4: the other two', () => readNode(pager, 4).keys, [3, 4]);
});

test('The new page goes into the parent right after the one that split', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, range(89, 127).reverse().map(even), 'insert rowids 127 down to 89, largest first');
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4], [108]]);
  insertAll(t, P, pager, root, range(70, 88).reverse().map(even), 'insert rowids 88 down to 70: page 3 fills up and splits');
  t.expect('page 3: keeps the left half', () => span(readNode(pager, 3).keys), span(range(70, 89)));
  t.expect('page 5, new: the right half', () => span(readNode(pager, 5).keys), span(range(90, 108)));
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 5, 4], [89, 108]]);
  t.expect('problems', () => shape(pager, root).problems, []);
});

test('Half is of the bytes, not of the cells', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[1, ['B'.repeat(3000)]]], 'insertRow(1, a text of 3,000 bytes): 3,008 bytes with the pointer');
  insertAll(t, P, pager, root, range(2, 11).map(even), 'insert rowids 2 to 11, of 107 bytes: they still fit');
  t.expect('the root is still a leaf', () => readNode(pager, root).leaf, true);
  insertAll(t, P, pager, root, [even(12)], 'insertRow(12): 3,008 + 11 × 107 = 4,185 bytes, and half is 2,092.5');
  t.expect('pageCount', () => pager.pageCount, 4);
  t.expect('page 3: the first cell alone is past half', () => readNode(pager, 3).keys, [1]);
  t.expect('page 4: the other 11', () => span(readNode(pager, 4).keys), span(range(2, 12)));
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4], [1]]);
});

test('The pointer of each cell counts in the sum', (t, P) => {
  const { pager, root } = empty(t, P);
  const tiny = (id: number): [number, Value[]] => [id, [null]];
  insertAll(t, P, pager, root, [[1, ['B'.repeat(1500)]]], 'insertRow(1, a text of 1,500 bytes)');
  insertAll(t, P, pager, root, range(2, 127).map(tiny), 'insert rowids 2 to 127, of 6 bytes each with the pointer');
  insertAll(t, P, pager, root, range(128, 400).map(tiny), 'insert rowids 128 to 400, of 7 bytes each with the pointer: the page fills up and splits');
  t.expect('page 3: 1,508 + 90 × 6 = 2,048 is the first sum past half of 4,091', () => span(readNode(pager, 3).keys), span(range(1, 91)));
});

test('Interior keys separate their children', (t, P) => {
  const { pager, root } = empty(t, P);
  const random = seeded(21);
  const list: [number, Value[]][] = shuffle(Array.from({ length: 400 }, (_, i) => i * 5 + 1), random)
    .map(id => [id, ['row ' + id, 'w'.repeat(Math.floor(random() * 150))]]);
  insertAll(t, P, pager, root, list, 'insert 400 rows in a shuffled order');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('depth of the leaves', () => s.depths, [1]);
  t.expect('rowids, from the bytes', () => s.keys.join(',') === sorted(list).map(r => r[0]).join(','), true);
});

test('Rows inserted in order', (t, P) => {
  const { pager, root } = empty(t, P);
  const list: [number, Value[]][] = Array.from({ length: 500 }, (_, i) => [i + 1, ['n' + (i + 1), i * 0.5]]);
  insertAll(t, P, pager, root, list, 'insert rowids 1 to 500 in order');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('the leaves all have the same depth', () => s.depths.length, 1);
  t.expect('every page but page 1 is in the tree', () => s.pages, pager.pageCount - 1);
  t.expect('the rows', () => same(rows(P, pager, root), list), true);
});

test('Rows of different sizes in random order', (t, P) => {
  const { pager, root } = empty(t, P);
  const random = seeded(8);
  const list: [number, Value[]][] = shuffle(Array.from({ length: 500 }, (_, i) => i + 1), random)
    .map(id => [id, [id % 9 === 0 ? null : 'v'.repeat(Math.floor(random() * 1200)), id]]);
  insertAll(t, P, pager, root, list, 'insert 500 rows of 0 to 1,200 bytes, shuffled');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('the leaves all have the same depth', () => s.depths.length, 1);
  t.expect('every page but page 1 is in the tree', () => s.pages, pager.pageCount - 1);
  t.expect('the rows', () => same(rows(P, pager, root), sorted(list)), true);
});

test('Rows that need a page each', (t, P) => {
  const { pager, root } = empty(t, P);
  const list: [number, Value[]][] = shuffle(Array.from({ length: 20 }, (_, i) => i + 1), seeded(2)).map(id => [id, ['p'.repeat(3000 + id)]]);
  insertAll(t, P, pager, root, list, 'insert 20 rows of about 3,000 bytes');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('depth of the leaves', () => s.depths, [1]);
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), Array.from({ length: 20 }, (_, i) => i + 1));
});

test('A big row between small ones splits the leaf in three', (t, P) => {
  const { pager, root } = empty(t, P);
  const small: [number, Value[]][] = Array.from({ length: 300 }, (_, i) => [2 * (i + 1), ['s'.repeat(20)]]);
  insertAll(t, P, pager, root, small, 'insert 300 rows of about 25 bytes, rowids 2, 4, …, 600');
  insertAll(t, P, pager, root, [[229, ['b'.repeat(4000)]]], 'insertRow(229, a text of 4,000 bytes), in the middle of a leaf');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('the leaves all have the same depth', () => s.depths.length, 1);
  t.expect('the rows', () => same(rows(P, pager, root), sorted([...small, [229, ['b'.repeat(4000)]]])), true);
});

test('Three parts: each page full before the next one starts', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, range(1, 30).map(i => even(i * 4)), 'insert 30 rows of 107 bytes, rowids 4, 8, …, 120');
  const big: [number, Value[]] = [42, ['b'.repeat(4000)]];
  insertAll(t, P, pager, root, [big], 'insertRow(42, a text of 4,000 bytes): 4,008 bytes with the pointer, between 40 and 44');
  t.expect('pageCount: three new pages', () => pager.pageCount, 5);
  t.expect('page 3: the 10 rows before it', () => span(readNode(pager, 3).keys), span(range(1, 10).map(i => i * 4)));
  t.expect('page 4: it alone, because the next row does not fit beside it', () => readNode(pager, 4).keys, [42]);
  t.expect('page 5: the 20 after it', () => span(readNode(pager, 5).keys), span(range(11, 30).map(i => i * 4)));
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4, 5], [40, 42]]);
  const other: [number, Value[]] = [102, ['c'.repeat(4000)]];
  insertAll(t, P, pager, root, [other], 'insertRow(102, another text of 4,000 bytes), in the middle of page 5, which is not the root');
  t.expect('page 5: keeps the first part', () => span(readNode(pager, 5).keys), span(range(11, 25).map(i => i * 4)));
  t.expect('page 6: it alone', () => readNode(pager, 6).keys, [102]);
  t.expect('page 7: the rest', () => span(readNode(pager, 7).keys), span(range(26, 30).map(i => i * 4)));
  t.expect('the root: [children, keys]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4, 5, 6, 7], [40, 42, 100, 102]]);
  t.expect('problems', () => shape(pager, root).problems, []);
});

test('The tree grows a third level, and the root stays put', (t, P) => {
  const { pager, root } = empty(t, P);
  // Rows of 2,100 bytes take a leaf each, and large rowids make interior cells wide: 400 rows
  // overflow one interior page.
  const list: [number, Value[]][] = shuffle(Array.from({ length: 400 }, (_, i) => (i + 1) * 1e12), seeded(4)).map(id => [id, ['y'.repeat(2100)]]);
  insertAll(t, P, pager, root, list, 'insert 400 rows of 2,100 bytes');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('depth of the leaves', () => s.depths, [2]);
  t.expect('the root page', () => root, 2);
  t.expect('the root is interior (kind 5)', () => pager.page(root).data[0], 5);
  t.expect('rowids, from the bytes', () => span(s.keys), span(sorted(list).map(r => r[0])));
});

test('Rowids from 0 to 2^53 - 1', (t, P) => {
  const { pager, root } = empty(t, P);
  const ids = [2 ** 53 - 1, 0, 2 ** 40, 1, 127, 128, 2 ** 31];
  insertAll(t, P, pager, root, ids.map(id => [id, [id]]), 'insert rowids 2^53 - 1, 0, 2^40, 1, 127, 128, 2^31');
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), ids.slice().sort((a, b) => a - b));
});

test('Every change reaches the disk', (t, P) => {
  const disk = new Disk();
  const { pager, root } = (() => {
    const made = { pager: new P.Pager(disk, 4), root: 0 };
    t.do('a pager with room for 4 pages; root = allocate(); root.init(13)', () => {
      const page = made.pager.allocate();
      page.init(PageKind.TABLE_LEAF);
      made.root = page.number;
    });
    return made;
  })();
  const list: [number, Value[]][] = shuffle(Array.from({ length: 600 }, (_, i) => i + 1), seeded(17)).map(id => [id, ['d'.repeat(100), id]]);
  insertAll(t, P, pager, root, list.slice(0, 300), 'insert 300 rows, shuffled');
  t.do('flush()', () => pager.flush());
  insertAll(t, P, pager, root, list.slice(300), 'insert 300 more');
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 4)', () => { again = new P.Pager(disk, 4); });
  const s = shape(again, root);
  t.expect('problems, read back', () => s.problems, []);
  t.expect('rowids, read back', () => span(s.keys), span(sorted(list).map(r => r[0])));
  t.expect('the rows, read back', () => same(rows(P, again, root), sorted(list)), true);
});
