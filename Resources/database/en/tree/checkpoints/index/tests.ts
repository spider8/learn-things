// Index tests: compareKeys on its own, then indexes built with your indexInsert and read with
// your IndexCursor. The shape and the keys in order are also read straight from the bytes.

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

const sign = (n: number) => (n < 0 ? -1 : n > 0 ? 1 : 0);

function compares(t: TestContext, P: TestPieces, a: Value[], b: Value[], expected: number): void {
  t.expect(`sign(compareKeys(${JSON.stringify(a)}, ${JSON.stringify(b)}))`, () => sign(P.compareKeys(a, b)), expected);
}

function index(t: TestContext, P: TestPieces, keys: Value[][], what: string, capacity = 64, disk = new Disk()): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(disk, capacity), root: 0 };
  t.do(what, () => {
    const page = made.pager.allocate();
    page.init(PageKind.INDEX_LEAF);
    made.root = page.number;
    for (const key of keys) P.indexInsert(made.pager, made.root, key);
  }, () => shot(made.pager, made.root));
  return made;
}

// Every key from first() on, with a limit in case next() never ends.
function scan(c: IndexCursor, limit: number): Value[][] {
  const out: Value[][] = [];
  for (let ok = c.first(); ok && out.length < limit; ok = c.next()) out.push(c.key());
  return out;
}

// Keys that sort the same as their number: ['k00007', 7].
const key = (i: number, width = 0): Value[] => ['k' + String(i).padStart(5, '0') + 'q'.repeat(width), i];

const range = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => from + i);

function inOrder(list: Value[][]): string {
  return list.map(k => JSON.stringify(k)).join('|');
}

test('NULL, then numbers, then text', (t, P) => {
  compares(t, P, [null], [0], -1);
  compares(t, P, [-1e300], ['-'], -1);
  compares(t, P, [99], ['1'], -1);
  compares(t, P, [''], [null], 1);
  compares(t, P, ['a'], [5], 1);
  compares(t, P, [null], [null], 0);
});

test('Numbers compare by value, integers and reals alike', (t, P) => {
  compares(t, P, [2], [10], -1);
  compares(t, P, [2], [2.0], 0);
  compares(t, P, [-1.5], [-1], -1);
  compares(t, P, [3], [2.5], 1);
  compares(t, P, [2 ** 53 - 1], [2 ** 53 - 2], 1);
});

test('Text compares by code point', (t, P) => {
  compares(t, P, ['B'], ['a'], -1);
  compares(t, P, ['abc'], ['abd'], -1);
  compares(t, P, ['ab'], ['abc'], -1);
  compares(t, P, ['é'], ['z'], 1);
  compares(t, P, ['\uFFFD'], ['😀'], -1);
  compares(t, P, ['ação'], ['ação'], 0);
});

test('A shorter key equals the keys it starts', (t, P) => {
  compares(t, P, ['ana'], ['ana', 7], 0);
  compares(t, P, ['ana', 3], ['ana', 7], -1);
  compares(t, P, ['ana', 7], ['bia'], -1);
  compares(t, P, [], [null, 1], 0);
  compares(t, P, ['ana', 7, 1], ['ana', 7, 2], -1);
  compares(t, P, ['ana', 7, 'b'], ['ana', 7, 'a'], 1);
});

test('Entries come back in key order', (t, P) => {
  const keys: Value[][] = [['b', 1], ['a', 2], ['c', 3], ['b', 0], [null, 4], [2.5, 5]];
  const { pager, root } = index(t, P, keys, 'indexInsert 6 keys');
  const c = new P.IndexCursor(pager, root);
  t.expect('keys from first() with next()', () => scan(c, 20), [[null, 4], [2.5, 5], ['a', 2], ['b', 0], ['b', 1], ['c', 3]]);
  t.expect('c.valid at the end', () => c.valid, false);
  t.expect('c.next() again', () => c.next(), false);
});

test('seek() stops at the first entry with a value', (t, P) => {
  const { pager, root } = index(t, P, [['b', 1], ['a', 2], ['b', 0], ['d', 9]], 'indexInsert 4 keys');
  const c = new P.IndexCursor(pager, root);
  t.expect("c.seek(['b'])", () => c.seek(['b']), true);
  t.expect('c.key()', () => c.key(), ['b', 0]);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.key()', () => c.key(), ['b', 1]);
  t.expect("c.seek(['c'])", () => c.seek(['c']), false);
  t.expect('c.key()', () => c.key(), ['d', 9]);
  t.expect("c.seek(['e'])", () => c.seek(['e']), false);
  t.expect('c.valid', () => c.valid, false);
  const empty = index(t, P, [], 'an empty index');
  t.expect('first() on an empty index', () => new P.IndexCursor(empty.pager, empty.root).first(), false);
});

test('A new cursor is on no entry', (t, P) => {
  const { pager, root } = index(t, P, [['b', 1], ['a', 2]], 'indexInsert 2 keys');
  let c!: IndexCursor;
  t.do('c = new IndexCursor(pager, root)', () => { c = new P.IndexCursor(pager, root); });
  t.expect('c.valid, before any move', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.key()', () => c.key(), ['a', 2]);
  t.expect("c.seek(['z']), past the last one", () => c.seek(['z']), false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.first() again', () => c.first(), true);
  t.expect('c.key()', () => c.key(), ['a', 2]);
});

test('A key too large for an index page is refused', (t, P) => {
  // n letters and rowid 1: a record of n + 4 bytes, a cell of n + 6.
  const { pager, root } = index(t, P, [['x'.repeat(996), 1]], "indexInsert(['x' × 996, 1]), a 1,002-byte cell");
  t.do('flush()', () => pager.flush());
  let error = '';
  t.do("indexInsert(['x' × 997, 1]), a 1,003-byte cell", () => {
    try {
      P.indexInsert(pager, root, ['x'.repeat(997), 1]);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      error = (e as Error).name;
    }
  }, () => shot(pager, root));
  t.expect('the error', () => error, 'RangeError');
  t.expect('entries', () => shape(pager, root, compareKeys).keys.length, 1);
  t.expect('isDirty(root): nothing changed, nothing is dirty', () => pager.isDirty(root), false);
});

test('The first split sends the middle entry up', (t, P) => {
  const keys = [1, 2, 3, 4, 5].map(i => key(i, 900));
  const { pager, root } = index(t, P, keys.slice(0, 4), 'indexInsert 4 keys of about 900 bytes');
  t.expect('the root is still a leaf', () => readNode(pager, root).leaf, true);
  t.do('indexInsert a fifth', () => P.indexInsert(pager, root, keys[4]), () => shot(pager, root));
  const top = readNode(pager, root);
  t.expect('the root page', () => root, 2);
  t.expect('the root is an index interior page (kind 2)', () => pager.page(root).data[0], 2);
  t.expect('entries in the root', () => top.keys.length, 1);
  t.expect('the children of the root: the left half on page 3, the right half on page 4', () => top.children, [3, 4]);
  const s = shape(pager, root, compareKeys);
  t.expect('problems', () => s.problems, []);
  t.expect('every entry once, in order', () => inOrder(s.keys), inOrder(keys));
});

// The rowids of the entries of a page, in the order they are in it.
const ids = (pager: Pager, n: number) => readNode(pager, n).keys.map(k => k[1] as number);

test('A full leaf splits at half the bytes, and the middle entry goes up', (t, P) => {
  // key(i, 100) with i from 2 to 127: a record of 111 bytes, a cell of 112, 114 with the pointer.
  const { pager, root } = index(t, P, range(2, 36).map(i => key(i, 100)), 'indexInsert 35 keys of 114 bytes with the pointer, rowids 2 to 36');
  t.expect('the root is still a leaf, with 98 bytes free', () => [readNode(pager, root).leaf, pager.page(root).freeSpace()], [true, 98]);
  t.do('indexInsert the 36th: 36 × 114 = 4,104 bytes, and half is 2,052', () => P.indexInsert(pager, root, key(37, 100)), () => shot(pager, root));
  t.expect('pageCount: two new pages', () => pager.pageCount, 4);
  t.expect('page 3: the first 18, which reach half', () => span(ids(pager, 3)), span(range(2, 19)));
  t.expect('the root: the next entry, and only it', () => ids(pager, root), [20]);
  t.expect('page 4: the rest', () => span(ids(pager, 4)), span(range(21, 37)));
  t.expect('the children of the root', () => readNode(pager, root).children, [3, 4]);
  t.do('indexInsert rowids 38 to 56: page 4 fills up and splits', () => {
    for (const i of range(38, 56)) P.indexInsert(pager, root, key(i, 100));
  }, () => shot(pager, root));
  t.expect('page 4: keeps the left half', () => span(ids(pager, 4)), span(range(21, 38)));
  t.expect('the root', () => ids(pager, root), [20, 39]);
  t.expect('page 5, new: the right half', () => span(ids(pager, 5)), span(range(40, 56)));
  t.expect('the children of the root', () => readNode(pager, root).children, [3, 4, 5]);
  t.expect('problems', () => shape(pager, root, compareKeys).problems, []);
});

test('Half is of the bytes, not of the entries', (t, P) => {
  // A key of 901 letters, which sorts before all the others: 910 bytes with the pointer.
  const big: Value[] = ['a' + 'q'.repeat(900), 1];
  const { pager, root } = index(t, P, [big, ...range(2, 28).map(i => key(i, 100))], 'indexInsert a key of 910 bytes and 27 of 114, rowids 2 to 28');
  t.expect('the root is still a leaf', () => readNode(pager, root).leaf, true);
  t.do('indexInsert one more: 910 + 28 × 114 = 4,102 bytes, and half is 2,051', () => P.indexInsert(pager, root, key(29, 100)), () => shot(pager, root));
  t.expect('pageCount', () => pager.pageCount, 4);
  t.expect('page 3: the big one and 11 small ones (2,164 bytes)', () => span(ids(pager, 3)), span(range(1, 12)));
  t.expect('the root', () => ids(pager, root), [13]);
  t.expect('page 4: the other 16', () => span(ids(pager, 4)), span(range(14, 29)));
});

test('The new page goes into the parent right after the one that split', (t, P) => {
  const { pager, root } = index(t, P, range(92, 127).reverse().map(i => key(i, 100)), 'indexInsert 36 keys, rowids 127 down to 92, largest first');
  t.expect('the root: [children, rowids]', () => [readNode(pager, root).children, ids(pager, root)], [[3, 4], [110]]);
  t.do('indexInsert rowids 91 down to 74: page 3 fills up and splits', () => {
    for (const i of range(74, 91).reverse()) P.indexInsert(pager, root, key(i, 100));
  }, () => shot(pager, root));
  t.expect('page 3: keeps the left half', () => span(ids(pager, 3)), span(range(74, 91)));
  t.expect('page 5, new: the right half', () => span(ids(pager, 5)), span(range(93, 109)));
  t.expect('the root: [children, rowids]', () => [readNode(pager, root).children, ids(pager, root)], [[3, 5, 4], [92, 110]]);
  t.expect('problems', () => shape(pager, root, compareKeys).problems, []);
});

test('Every entry is in exactly one page', (t, P) => {
  const keys = shuffle(Array.from({ length: 150 }, (_, i) => key(i, 600)), seeded(14));
  const { pager, root } = index(t, P, keys, 'indexInsert 150 keys of about 610 bytes, shuffled');
  const s = shape(pager, root, compareKeys);
  t.expect('problems', () => s.problems, []);
  t.expect('depth of the leaves', () => s.depths, [2]);
  t.expect('entries, counting interior pages', () => s.keys.length, 150);
  t.expect('in order', () => s.keys.every((k, i) => k[1] === i), true);
  t.expect('every page but page 1 is in the index', () => s.pages, pager.pageCount - 1);
});

test('The cursor visits interior entries too', (t, P) => {
  const keys = shuffle(Array.from({ length: 150 }, (_, i) => key(i, 600)), seeded(15));
  const { pager, root } = index(t, P, keys, 'indexInsert 150 keys of about 610 bytes, shuffled');
  const c = new P.IndexCursor(pager, root);
  let seen: Value[][] = [];
  t.do('scan from first() with next()', () => { seen = scan(c, 200); });
  t.expect('entries seen', () => seen.length, 150);
  t.expect('in order', () => seen.every((k, i) => k[1] === i), true);
  // An entry kept in the root: seek must stop there, and next must go down to the right.
  const middle = readNode(pager, root).keys[0] as Value[];
  t.expect(`c.seek(${JSON.stringify(label(middle))}…)`, () => c.seek(middle), true);
  t.expect('c.key()[1]', () => c.key()[1], middle[1]);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.key()[1]', () => c.key()[1], (middle[1] as number) + 1);
});

test('Many entries with the same value', (t, P) => {
  const random = seeded(19);
  const keys: Value[][] = shuffle(Array.from({ length: 210 }, (_, i): Value[] => [['ana', 'bia', 'caio'][i % 3] + ' ' + 'm'.repeat(60), i]), random);
  const { pager, root } = index(t, P, keys, 'indexInsert 210 keys: 3 values, 70 rowids each');
  const c = new P.IndexCursor(pager, root);
  const value = 'bia ' + 'm'.repeat(60);
  const rowids: number[] = [];
  t.do("seek(['bia …']), then next() while the value is the same", () => {
    for (let ok = c.seek([value]); ok && rowids.length < 700 && c.key()[0] === value; ok = c.next()) rowids.push(c.key()[1] as number);
  });
  t.expect('how many', () => rowids.length, 70);
  t.expect('rowids in order', () => rowids.every((r, i) => r === 1 + 3 * i), true);
  t.expect('problems', () => shape(pager, root, compareKeys).problems, []);
});

test('NULLs, numbers and text in one index', (t, P) => {
  const values: Value[] = [null, 'b', 3, -2.5, 'a', null, 10, 'B', 2 ** 40, ''];
  const keys = shuffle(values.map((v, i): Value[] => [v, i]), seeded(23));
  const { pager, root } = index(t, P, keys, 'indexInsert 10 keys of every type');
  const c = new P.IndexCursor(pager, root);
  t.expect('the values in order', () => scan(c, 20).map(k => k[0]), [null, null, -2.5, 3, 10, 2 ** 40, '', 'B', 'a', 'b']);
});

test('Every change reaches the disk', (t, P) => {
  const disk = new Disk();
  const keys = shuffle(Array.from({ length: 200 }, (_, i) => key(i, 100)), seeded(29));
  const { pager, root } = index(t, P, keys.slice(0, 100), 'with room for 4 pages, indexInsert 100 keys', 4, disk);
  t.do('flush()', () => pager.flush());
  t.do('indexInsert another 100', () => {
    for (const k of keys.slice(100)) P.indexInsert(pager, root, k);
  }, () => shot(pager, root));
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 4)', () => { again = new P.Pager(disk, 4); }, () => shot(again, root));
  const s = shape(again, root, compareKeys);
  t.expect('problems, read back', () => s.problems, []);
  t.expect('entries, read back', () => s.keys.length, 200);
  t.expect('in order, read back', () => s.keys.every((k, i) => k[1] === i), true);
});

test('At the end of a tree with levels, next() stays false', (t, P) => {
  const keys = Array.from({ length: 150 }, (_, i) => key(i, 600));
  const { pager, root } = index(t, P, keys, 'indexInsert 150 keys of about 610 bytes');
  const c = new P.IndexCursor(pager, root);
  t.expect('keys from first() with next()', () => scan(c, 200).length, 150);
  t.expect('c.next() again, twice', () => [c.next(), c.next()], [false, false]);
  t.expect("c.seek(['z']), past the last one", () => c.seek(['z']), false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
});
