// Cursor tests. The tables are built with the reference insertRow (and deleteRow, in two
// tests), so only the cursor is yours.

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

// A table of three levels: 400 rows of 2,100 bytes, a leaf each, and rowids large enough to
// make interior cells wide, so 400 rows overflow one interior page. Built once with the
// reference and saved as a file, because building it takes longer than the test itself.
var threeLevelFile: Uint8Array | null = null;

function threeLevels(t: TestContext, P: TestPieces): { pager: Pager; root: number; ids: number[] } {
  const ids = Array.from({ length: 400 }, (_, i) => (i + 1) * 1e12);
  const made = { pager: null as unknown as Pager, root: 2, ids };
  t.do('a table of 400 rows of 2,100 bytes, rowids 1e12 to 400e12, in three levels', () => {
    if (!threeLevelFile) {
      const pager = new Pager(new Disk(), 64);
      const root = pager.allocate();
      root.init(PageKind.TABLE_LEAF);
      for (const id of shuffle(ids.slice(), seeded(11))) insertRow(pager, root.number, id, ['y'.repeat(2100), id]);
      pager.flush();
      threeLevelFile = pager.disk.bytes();
    }
    made.pager = new P.Pager(Disk.fromBytes(threeLevelFile), 64);
  }, () => shot(made.pager, made.root));
  return made;
}

// A table built with the reference insertRow: rowids from `ids`, each row [text, rowid * 3].
function table(t: TestContext, P: TestPieces, ids: number[], text: (id: number) => string, what: string): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(new Disk(), 64), root: 0 };
  t.do(what, () => {
    const page = made.pager.allocate();
    page.init(PageKind.TABLE_LEAF);
    made.root = page.number;
    for (const id of ids) P.insertRow(made.pager, made.root, id, [text(id), id * 3]);
  }, () => shot(made.pager, made.root));
  return made;
}

const short = (id: number) => 'row ' + id + ' ' + 'x'.repeat(40);

// Rowids 10, 20, …, 3000 in a shuffled order: several leaves under one root.
function twoLevels(t: TestContext, P: TestPieces) {
  const ids = shuffle(Array.from({ length: 300 }, (_, i) => (i + 1) * 10), seeded(5));
  return table(t, P, ids, short, 'insert rowids 10, 20, …, 3000 in a shuffled order');
}

// Every rowid the cursor visits from first(), with a limit in case next() never ends.
function scan(c: Cursor, limit: number): number[] {
  const out: number[] = [];
  if (!c.first()) return out;
  out.push(c.rowid());
  while (out.length < limit && c.next()) out.push(c.rowid());
  return out;
}

test('An empty table has no rows to stop on', (t, P) => {
  const one = table(t, P, [1], short, 'a table of one row');
  t.expect('first() on the table of one row', () => new P.Cursor(one.pager, one.root).first(), true);
  const { pager, root } = table(t, P, [], short, 'an empty table');
  let c!: Cursor;
  t.do('c = new Cursor(pager, root)', () => { c = new P.Cursor(pager, root); });
  t.expect('c.first()', () => c.first(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.last()', () => c.last(), false);
  t.expect('c.seek(1)', () => c.seek(1), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
});

test('A new cursor is on no row', (t, P) => {
  const { pager, root } = table(t, P, [3, 1, 2], short, 'insert rowids 3, 1, 2');
  let c!: Cursor;
  t.do('c = new Cursor(pager, root)', () => { c = new P.Cursor(pager, root); });
  t.expect('c.valid, before any move', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 1);
});

test('One leaf, in rowid order', (t, P) => {
  const { pager, root } = table(t, P, [3, 1, 2], short, 'insert rowids 3, 1, 2');
  const c = new P.Cursor(pager, root);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 1);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 2);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 3);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
});

test('record() decodes the row under the cursor', (t, P) => {
  const { pager, root } = table(t, P, [], short, 'an empty table');
  t.do("insertRow(7, [null, -2.5, 'ação', 2 ** 40])", () => P.insertRow(pager, root, 7, [null, -2.5, 'ação', 2 ** 40]), () => shot(pager, root));
  t.do("insertRow(8, [])", () => P.insertRow(pager, root, 8, []), () => shot(pager, root));
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(7)', () => c.seek(7), true);
  t.expect('c.record()', () => c.record(), [null, -2.5, 'ação', 2 ** 40]);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.record()', () => c.record(), []);
});

test('next() walks across every leaf', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  let seen: number[] = [];
  t.do('scan from first() with next()', () => { seen = scan(c, 400); });
  t.expect('rowids seen', () => span(seen), span(shape(pager, root).keys));
  t.expect('all of them, in order', () => seen.join(',') === shape(pager, root).keys.join(','), true);
  t.expect('c.valid at the end', () => c.valid, false);
});

test('last() goes down the right edge', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 3000);
  t.expect('c.record()', () => c.record(), [short(3000), 9000]);
  t.expect('c.next()', () => c.next(), false);
});

test('seek() finds an exact rowid', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  for (const id of [10, 1230, 2990, 3000]) {
    t.expect(`c.seek(${id})`, () => c.seek(id), true);
    t.expect('c.rowid()', () => c.rowid(), id);
  }
  t.expect('c.record()', () => c.record(), [short(3000), 9000]);
});

test('seek() finds the row whose rowid is a key of the interior page', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  // The key is the largest rowid of its left child: the row is there, and not in the next leaf.
  const c = new P.Cursor(pager, root);
  for (const edge of readNode(pager, root).keys.slice(0, 3)) {
    t.expect(`c.seek(${edge})`, () => c.seek(edge), true);
    t.expect('c.rowid()', () => c.rowid(), edge);
    t.expect('c.next()', () => c.next(), true);
    t.expect('c.rowid()', () => c.rowid(), edge + 10);
  }
});

test('seek() of a missing rowid stops at the next one', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(0)', () => c.seek(0), false);
  t.expect('c.rowid()', () => c.rowid(), 10);
  t.expect('c.seek(1234)', () => c.seek(1234), false);
  t.expect('c.valid', () => c.valid, true);
  t.expect('c.rowid()', () => c.rowid(), 1240);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 1250);
});

test('seek() past the last row of a leaf goes on to the next leaf', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  // The first key of the root is the largest rowid in its first leaf. Once that row is
  // deleted, the key stays: a seek for it ends past the last row of the first leaf.
  const edge = readNode(pager, root).keys[0];
  t.do(`deleteRow(${edge}) with the reference`, () => P.deleteRow(pager, root, edge), () => shot(pager, root));
  const c = new P.Cursor(pager, root);
  t.expect(`c.seek(${edge})`, () => c.seek(edge), false);
  t.expect('c.valid', () => c.valid, true);
  t.expect('c.rowid()', () => c.rowid(), edge + 10);
  t.expect(`c.seek(${edge - 5})`, () => c.seek(edge - 5), false);
  t.expect('c.rowid()', () => c.rowid(), edge + 10);
  t.expect(`c.seek(${edge - 10})`, () => c.seek(edge - 10), true);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), edge + 10);
});

test('seek() past the end of the table', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(3001)', () => c.seek(3001), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.next() again', () => c.next(), false);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 10);
});

test('Every move starts again from the root', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(1230)', () => c.seek(1230), true);
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 3000);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.last() again', () => c.last(), true);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 10);
  let seen: number[] = [];
  t.do('next() to the end', () => { seen = [c.rowid()]; while (seen.length < 400 && c.next()) seen.push(c.rowid()); });
  t.expect('rowids seen', () => span(seen), span(shape(pager, root).keys));
  t.expect('c.seek(20)', () => c.seek(20), true);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 30);
});

test('A row put in after new Cursor is seen by the next move', (t, P) => {
  const { pager, root } = table(t, P, [10, 20], short, 'insert rowids 10 and 20');
  let c!: Cursor;
  t.do('c = new Cursor(pager, root)', () => { c = new P.Cursor(pager, root); });
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 20);
  t.do('insertRow(30)', () => P.insertRow(pager, root, 30, [short(30), 90]), () => shot(pager, root));
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 30);
});

test('Three levels deep', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('depth of the leaves', () => shape(pager, root).depths, [2]);
  let seen: number[] = [];
  t.do('scan from first() with next()', () => { seen = scan(c, 500); });
  t.expect('rowids seen', () => span(seen), span(ids));
  t.expect('all of them, in order', () => seen.join(',') === ids.join(','), true);
  t.expect('c.seek(200e12 + 1)', () => c.seek(200e12 + 1), false);
  t.expect('c.rowid()', () => c.rowid(), 201e12);
  t.expect('c.record()', () => c.record(), ['y'.repeat(2100), 201e12]);
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 400e12);
});

test('A table with gaps left by deletes', (t, P) => {
  const ids = shuffle(Array.from({ length: 600 }, (_, i) => i + 1), seeded(3));
  const { pager, root } = table(t, P, ids, short, 'insert rowids 1 to 600 in a shuffled order');
  t.do('delete every rowid from 101 to 400, and the multiples of 7', () => {
    for (let id = 1; id <= 600; id++) if ((id > 100 && id <= 400) || id % 7 === 0) P.deleteRow(pager, root, id);
  }, () => shot(pager, root));
  const left = Array.from({ length: 600 }, (_, i) => i + 1).filter(id => !((id > 100 && id <= 400) || id % 7 === 0));
  const c = new P.Cursor(pager, root);
  let seen: number[] = [];
  t.do('scan from first() with next()', () => { seen = scan(c, 700); });
  t.expect('rowids seen', () => span(seen), span(left));
  t.expect('all of them, in order', () => seen.join(',') === left.join(','), true);
  t.expect('c.seek(150)', () => c.seek(150), false);
  t.expect('c.rowid()', () => c.rowid(), 401);
  t.expect('c.seek(98)', () => c.seek(98), false);
  t.expect('c.rowid()', () => c.rowid(), 99);
});
