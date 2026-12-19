// deleteRow tests. The tables are built with the reference insertRow, read back with the
// reference Cursor, and their shape and free list come straight from the bytes.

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
  } catch {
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

function table(t: TestContext, P: TestPieces, ids: number[], size: number, what: string, capacity = 64, disk = new Disk()): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(disk, capacity), root: 0 };
  t.do(what, () => {
    const page = made.pager.allocate();
    page.init(PageKind.TABLE_LEAF);
    made.root = page.number;
    for (const id of ids) P.insertRow(made.pager, made.root, id, ['r'.repeat(size), id]);
  }, () => shot(made.pager, made.root));
  return made;
}

function remove(t: TestContext, P: TestPieces, pager: Pager, root: number, ids: number[], what: string): boolean[] {
  const results: boolean[] = [];
  t.do(what, () => {
    for (const id of ids) results.push(P.deleteRow(pager, root, id));
  }, () => shot(pager, root));
  return results;
}

function rowids(P: TestPieces, pager: Pager, root: number, limit = 5000): number[] {
  const c = new P.Cursor(pager, root);
  const out: number[] = [];
  for (let ok = c.first(); ok && out.length < limit; ok = c.next()) out.push(c.rowid());
  return out;
}

const range = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => from + i);

// Several leaves under one root: rowids 1 to 400, rows of about 60 bytes, shuffled.
function twoLevels(t: TestContext, P: TestPieces, capacity = 64, disk = new Disk()) {
  return table(t, P, shuffle(range(1, 400), seeded(9)), 50, 'insert rowids 1 to 400, shuffled', capacity, disk);
}

// Every page of the file is page 1, a page of the tree or a free page.
function accounted(pager: Pager, root: number): boolean {
  return 1 + shape(pager, root).pages + freePages(pager) === pager.pageCount;
}

test('Deleting a rowid that is not there changes nothing', (t, P) => {
  const ids = range(1, 200).map(i => i * 10);
  const { pager, root } = table(t, P, ids, 50, 'insert rowids 10, 20, …, 2000');
  const before = JSON.stringify(shot(pager, root));
  const results = remove(t, P, pager, root, [5, 15, 2001, 0], 'deleteRow 5, 15, 2001, 0');
  t.expect('the results', () => results, [false, false, false, false]);
  t.expect('the tree did not change', () => JSON.stringify(shot(pager, root)) === before, true);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(ids));
});

test('Deleting a row', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  t.expect('deleteRow(200)', () => P.deleteRow(pager, root, 200), true);
  t.expect('deleteRow(200) again', () => P.deleteRow(pager, root, 200), false);
  const c = new P.Cursor(pager, root);
  t.expect('cursor.seek(200)', () => c.seek(200), false);
  t.expect('cursor.rowid()', () => c.rowid(), 201);
  t.expect('the other rows', () => rowids(P, pager, root).join(',') === range(1, 400).filter(i => i !== 200).join(','), true);
  t.expect('problems', () => shape(pager, root).problems, []);
});

test('The root leaf may be left empty', (t, P) => {
  const { pager, root } = table(t, P, [1, 2], 10, 'insert rowids 1, 2');
  const results = remove(t, P, pager, root, [2, 1], 'deleteRow 2, 1');
  t.expect('the results', () => results, [true, true]);
  t.expect('the root is still a table leaf (kind 13)', () => pager.page(root).data[0], 13);
  t.expect('cells in the root', () => readNode(pager, root).keys.length, 0);
  t.expect('free pages', () => freePages(pager), 0);
  t.expect('rowids', () => rowids(P, pager, root), []);
});

test('An empty leaf leaves the tree and goes to the free list', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const leaf = readNode(pager, root).children[1];
  const doomed = readNode(pager, leaf).keys;
  const pages = shape(pager, root).pages;
  const results = remove(t, P, pager, root, doomed, `delete every row of page ${leaf}, the second leaf`);
  t.expect('every delete returned true', () => results.every(r => r), true);
  t.expect('pages in the tree', () => shape(pager, root).pages, pages - 1);
  t.expect('free pages', () => freePages(pager), 1);
  t.expect('the first free page (header byte 32)', () => getU32(pager.page(1).data, Header.FIRST_FREELIST_TRUNK), leaf);
  t.expect('problems', () => shape(pager, root).problems, []);
  t.expect('rowids', () => rowids(P, pager, root).join(',') === range(1, 400).filter(i => !doomed.includes(i)).join(','), true);
});

test('Emptying the rightmost leaf', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const children = readNode(pager, root).children;
  const leaf = children[children.length - 1];
  const doomed = readNode(pager, leaf).keys;
  remove(t, P, pager, root, doomed, `delete every row of page ${leaf}, the right child of the root`);
  t.expect('the right child of the root', () => readNode(pager, root).children.slice(-1)[0], children[children.length - 2]);
  t.expect('free pages', () => freePages(pager), 1);
  t.expect('problems', () => shape(pager, root).problems, []);
  t.expect('the last rowid', () => rowids(P, pager, root).slice(-1)[0], doomed[0] - 1);
});

test('A root left with one child takes its place', (t, P) => {
  const { pager, root } = table(t, P, [1, 2, 3, 4, 5], 1000, 'insert 5 rows of 1,000 bytes: a root and 2 leaves');
  const [left, right] = readNode(pager, root).children;
  const keep = readNode(pager, right).keys;
  remove(t, P, pager, root, readNode(pager, left).keys, `delete every row of page ${left}`);
  t.expect('the root page', () => root, 2);
  t.expect('the root is a table leaf again (kind 13)', () => pager.page(root).data[0], 13);
  t.expect('the rows in the root', () => readNode(pager, root).keys, keep);
  t.expect('free pages', () => freePages(pager), 2);
  t.expect('pageCount', () => pager.pageCount, 4);
});

test('Deleting everything frees every page but the root', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const results = remove(t, P, pager, root, shuffle(range(1, 400), seeded(31)), 'delete rowids 1 to 400, shuffled');
  t.expect('every delete returned true', () => results.every(r => r), true);
  t.expect('the root is an empty leaf', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 0]);
  t.expect('free pages', () => freePages(pager), pager.pageCount - 2);
});

test('Keys still separate their children after many deletes', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const random = seeded(12);
  const doomed = range(1, 400).filter(() => random() < 0.6);
  remove(t, P, pager, root, shuffle(doomed.slice(), random), `delete ${doomed.length} random rows`);
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('the leaves all have the same depth', () => s.depths.length, 1);
  t.expect('every page is in the tree or free', () => accounted(pager, root), true);
  t.expect('rowids', () => s.keys.join(',') === range(1, 400).filter(i => !doomed.includes(i)).join(','), true);
});

test('Freed pages are used again', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  remove(t, P, pager, root, range(1, 300), 'delete rowids 1 to 300');
  const pages = pager.pageCount;
  t.expect('free pages', () => freePages(pager) > 0, true);
  t.do('insert rowids 1001 to 1300 with the reference insertRow', () => {
    for (let id = 1001; id <= 1300; id++) P.insertRow(pager, root, id, ['r'.repeat(50), id]);
  }, () => shot(pager, root));
  t.expect('the file grew only after the free list ran out', () => pager.pageCount === pages || freePages(pager) === 0, true);
  t.expect('every page is in the tree or free', () => accounted(pager, root), true);
});

test('A three-level tree shrinks to its root', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const order = shuffle(ids.slice(), seeded(13));
  remove(t, P, pager, root, order.slice(0, 250), 'delete 250 of them, shuffled');
  const left = order.slice(250).sort((a, b) => a - b);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(left));
  t.expect('every page is in the tree or free', () => accounted(pager, root), true);
  remove(t, P, pager, root, order.slice(250), 'delete the other 150');
  t.expect('the root is an empty leaf', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 0]);
  t.expect('free pages', () => freePages(pager), pager.pageCount - 2);
});

test('Leaves stay at one depth while deleting from the left', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const order = ids.slice();
  let uneven = 0;
  const problems: string[] = [];
  t.do('delete them from the smallest rowid, reading the tree after every 10', () => {
    order.slice(0, -1).forEach((id, i) => {
      P.deleteRow(pager, root, id);
      if (i % 10 !== 9) return;
      const s = shape(pager, root);
      if (s.depths.length > 1) uneven++;
      problems.push(...s.problems.slice(0, 1));
    });
  }, () => shot(pager, root));
  t.expect('times the leaves were at different depths', () => uneven, 0);
  t.expect('problems seen along the way', () => problems.slice(0, 3), []);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(order.slice(-1)));
  t.expect('the root is a leaf with one row', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 1]);
  t.expect('every page is in the tree or free', () => accounted(pager, root), true);
});

test('Leaves stay at one depth while deleting from the right', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const order = ids.slice().reverse();
  let uneven = 0;
  const problems: string[] = [];
  t.do('delete them from the largest rowid, reading the tree after every 10', () => {
    order.slice(0, -1).forEach((id, i) => {
      P.deleteRow(pager, root, id);
      if (i % 10 !== 9) return;
      const s = shape(pager, root);
      if (s.depths.length > 1) uneven++;
      problems.push(...s.problems.slice(0, 1));
    });
  }, () => shot(pager, root));
  t.expect('times the leaves were at different depths', () => uneven, 0);
  t.expect('problems seen along the way', () => problems.slice(0, 3), []);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(order.slice(-1)));
  t.expect('the root is a leaf with one row', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 1]);
  t.expect('every page is in the tree or free', () => accounted(pager, root), true);
});

test('Every change reaches the disk', (t, P) => {
  const disk = new Disk();
  const { pager, root } = twoLevels(t, P, 4, disk);
  t.do('flush()', () => pager.flush());
  remove(t, P, pager, root, range(50, 350), 'with room for 4 pages, delete rowids 50 to 350');
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 4)', () => { again = new P.Pager(disk, 4); }, () => shot(again, root));
  const left = range(1, 400).filter(i => i < 50 || i > 350);
  t.expect('rowids, read back', () => rowids(P, again, root).join(',') === left.join(','), true);
  t.expect('problems, read back', () => shape(again, root).problems, []);
  t.expect('every page is in the tree or free, read back', () => accounted(again, root), true);
});
