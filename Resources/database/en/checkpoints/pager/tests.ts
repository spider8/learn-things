// Pager tests. The disk counts its reads and writes, and a LogDisk also remembers which pages
// were written, in order. Header fields are read straight from the bytes of page 1.

class LogDisk extends Disk {
  log: number[] = [];

  write(n: number, data: Uint8Array): void {
    this.log.push(n);
    super.write(n, data);
  }
}

// A file with `pages` pages: page 1 from newFirstPage, the others with their number in byte 0.
function file(pages: number): LogDisk {
  const disk = new LogDisk();
  disk.write(1, newFirstPage());
  for (let n = 2; n <= pages; n++) {
    const data = new Uint8Array(PAGE_SIZE);
    data[0] = n;
    disk.write(n, data);
  }
  disk.log = [];
  disk.reads = 0;
  disk.writes = 0;
  return disk;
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

// The free list, read from the bytes of page 1 and of each trunk: [trunk, [leaves]] per trunk.
function freeList(pager: Pager): { count: number; trunks: [number, number[]][] } {
  const header = pager.page(1).data;
  const trunks: [number, number[]][] = [];
  for (let n = getU32(header, Header.FIRST_FREELIST_TRUNK); n !== 0 && trunks.length < 50; ) {
    const data = pager.page(n).data;
    const leaves: number[] = [];
    const count = getU32(data, 4);
    for (let i = 0; i < Math.min(count, 1100); i++) leaves.push(getU32(data, 8 + 4 * i));
    trunks.push([n, leaves.length > 6 ? [...leaves.slice(0, 3), -1, ...leaves.slice(-2)] : leaves]);
    n = getU32(data, 0);
  }
  return { count: getU32(header, Header.FREELIST_COUNT), trunks };
}

test('A new file gets page 1; an old one is left alone', (t, P) => {
  const disk = new LogDisk();
  let pager!: Pager;
  t.do('pager = new Pager(new Disk(), 4)', () => { pager = new P.Pager(disk, 4); });
  t.expect('disk.pageCount()', () => disk.pageCount(), 1);
  t.expect('pages written', () => disk.log, [1]);
  t.expect('pageCount', () => pager.pageCount, 1);
  t.expect('the first 15 bytes', () => utf8Decode(pager.page(1).data.slice(0, 15)), 'SQLite format 3');
  const old = file(3);
  t.do('pager = new Pager(disk with 3 pages, 4)', () => { pager = new P.Pager(old, 4); });
  t.expect('pageCount', () => pager.pageCount, 3);
  t.expect('disk.writes', () => old.writes, 0);
  t.expect('page(3).data[0]', () => pager.page(3).data[0], 3);
  t.expect('page(0) throws', () => throws(() => pager.page(0)), true);
  t.expect('page(4) throws', () => throws(() => pager.page(4)), true);
});

test('A page read twice comes from memory', (t, P) => {
  const disk = file(3);
  const pager = new P.Pager(disk, 4);
  let a!: Page;
  let b!: Page;
  t.do('a = page(2)', () => { a = pager.page(2); });
  t.do('b = page(2)', () => { b = pager.page(2); });
  t.expect('disk.reads', () => disk.reads, 1);
  t.expect('a === b', () => a === b, true);
  t.expect('a.number', () => a.number, 2);
  t.expect('cachedPages()', () => pager.cachedPages(), [2]);
});

test('A full cache lets go of the least recently used page', (t, P) => {
  const disk = file(5);
  const pager = new P.Pager(disk, 2);
  t.do('page(2), page(3), page(2)', () => { pager.page(2); pager.page(3); pager.page(2); }, () => pager.cachedPages());
  t.expect('cachedPages(), least recent first', () => pager.cachedPages(), [3, 2]);
  t.do('page(4)', () => { pager.page(4); }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 4]);
  t.expect('disk.reads', () => disk.reads, 3);
  t.do('page(3)', () => { pager.page(3); });
  t.expect('disk.reads: page 3 was read again', () => disk.reads, 4);
  t.expect('cachedPages()', () => pager.cachedPages(), [4, 3]);
});

test('A dirty page stays in memory until flush', (t, P) => {
  const disk = file(6);
  const pager = new P.Pager(disk, 2);
  let two!: Page;
  t.do('two = page(2); two.data[1] = 42; markDirty(two)', () => {
    two = pager.page(2);
    two.data[1] = 42;
    pager.markDirty(two);
  });
  t.expect('isDirty(2)', () => pager.isDirty(2), true);
  t.expect('isDirty(3)', () => pager.isDirty(3), false);
  t.do('page(3), page(4), page(5), page(6)', () => [3, 4, 5, 6].forEach(n => pager.page(n)), () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 6]);
  t.expect('page(2) === two', () => pager.page(2) === two, true);
  t.expect('page(2).data[1]', () => pager.page(2).data[1], 42);
  t.expect('disk.writes', () => disk.writes, 0);
});

test('With every page dirty, the cache grows past its capacity', (t, P) => {
  const pager = new P.Pager(file(4), 1);
  t.do('markDirty(page(2)); markDirty(page(3)); page(4)', () => {
    pager.markDirty(pager.page(2));
    pager.markDirty(pager.page(3));
    pager.page(4);
  }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 4]);
  t.do('page(1)', () => { pager.page(1); }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 1]);
});

test('flush lets no page go, even above the capacity', (t, P) => {
  const pager = new P.Pager(file(4), 1);
  t.do('with room for 1 page: markDirty(page(2)); markDirty(page(3)); markDirty(page(4))', () => {
    [2, 3, 4].forEach(n => pager.markDirty(pager.page(n)));
  }, () => pager.cachedPages());
  t.do('flush()', () => pager.flush(), () => pager.cachedPages());
  t.expect('pages 2, 3 and 4 are still in memory', () => [2, 3, 4].every(n => pager.cachedPages().includes(n)), true);
});

test('flush writes the dirty pages in order, page 1 included', (t, P) => {
  const disk = file(4);
  const pager = new P.Pager(disk, 8);
  t.do('change pages 4 and 2, markDirty both', () => {
    const four = pager.page(4);
    four.data[9] = 4;
    pager.markDirty(four);
    const two = pager.page(2);
    two.data[9] = 2;
    pager.markDirty(two);
  });
  t.do('flush()', () => pager.flush());
  t.expect('pages written', () => disk.log, [1, 2, 4]);
  t.expect('the disk has the change on page 2', () => disk.read(2)[9], 2);
  t.expect('the disk has the change on page 4', () => disk.read(4)[9], 4);
  t.expect('isDirty(2)', () => pager.isDirty(2), false);
  t.expect('isDirty(1)', () => pager.isDirty(1), false);
  t.expect('pages 2 and 4 are still in memory', () => [2, 4].every(n => pager.cachedPages().includes(n)), true);
  t.do('flush() again, nothing dirty', () => pager.flush());
  t.expect('pages written', () => disk.log, [1, 2, 4]);
});

test('flush leaves the clean pages alone', (t, P) => {
  const disk = file(6);
  const pager = new P.Pager(disk, 8);
  t.do('read pages 2 to 6, markDirty(page(4))', () => {
    [2, 3, 4, 5, 6].forEach(n => pager.page(n));
    pager.markDirty(pager.page(4));
  }, () => pager.cachedPages());
  t.do('flush()', () => pager.flush(), () => pager.cachedPages());
  t.expect('pages written', () => disk.log, [1, 4]);
});

test('markDirty does not change the order of the cache', (t, P) => {
  const pager = new P.Pager(file(6), 3);
  let two!: Page;
  t.do('two = page(2); page(3); page(4)', () => { two = pager.page(2); pager.page(3); pager.page(4); }, () => pager.cachedPages());
  t.do('markDirty(two)', () => pager.markDirty(two), () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 4]);
  t.do('page(5)', () => { pager.page(5); }, () => pager.cachedPages());
  t.expect('cachedPages(): 2 is the oldest, but it is dirty; 3 leaves', () => pager.cachedPages(), [2, 4, 5]);
});

test('After flush, the cache fits its capacity again', (t, P) => {
  const pager = new P.Pager(file(5), 1);
  t.do('with room for 1 page: markDirty(page(2)); markDirty(page(3)); markDirty(page(4))', () => {
    [2, 3, 4].forEach(n => pager.markDirty(pager.page(n)));
  }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 4]);
  t.do('flush()', () => pager.flush(), () => pager.cachedPages());
  t.do('page(5)', () => { pager.page(5); }, () => pager.cachedPages());
  t.expect('cachedPages(): every clean page left', () => pager.cachedPages(), [5]);
});

test('flush updates the file header', (t, P) => {
  const disk = file(2);
  const pager = new P.Pager(disk, 8);
  t.do('markDirty(page(2)); flush()', () => {
    pager.markDirty(pager.page(2));
    pager.flush();
  }, () => ({ changes: getU32(disk.bytes(), Header.CHANGE_COUNTER) }));
  t.expect('change counter (byte 24)', () => getU32(disk.bytes(), 24), 1);
  t.expect('version-valid-for (byte 92)', () => getU32(disk.bytes(), 92), 1);
  t.do('markDirty(page(2)); flush()', () => {
    pager.markDirty(pager.page(2));
    pager.flush();
  });
  t.expect('change counter', () => getU32(disk.bytes(), 24), 2);
  t.expect('version-valid-for', () => getU32(disk.bytes(), 92), 2);
  t.expect('page count (byte 28)', () => getU32(disk.bytes(), 28), 2);
  const lagging = file(2);
  t.do('a file with byte 24 at 7 and byte 92 at 3; markDirty(page(2)); flush()', () => {
    const first = lagging.read(1);
    putU32(first, 24, 7);
    putU32(first, 92, 3);
    lagging.write(1, first);
    const other = new P.Pager(lagging, 8);
    other.markDirty(other.page(2));
    other.flush();
  });
  t.expect('change counter', () => getU32(lagging.bytes(), 24), 8);
  t.expect('version-valid-for gets the same value', () => getU32(lagging.bytes(), 92), 8);
});

test('allocate grows the file at the next flush', (t, P) => {
  const disk = file(2);
  const pager = new P.Pager(disk, 8);
  let page!: Page;
  t.do('page = allocate()', () => { page = pager.allocate(); });
  t.expect('page.number', () => page.number, 3);
  t.expect('pageCount', () => pager.pageCount, 3);
  t.expect('the page is blank', () => page.data.every(b => b === 0), true);
  t.expect('isDirty(3)', () => pager.isDirty(3), true);
  t.expect('page(3) === page', () => pager.page(3) === page, true);
  t.expect('disk.pageCount(), before flush', () => disk.pageCount(), 2);
  t.do('page.data[0] = 13; allocate(); flush()', () => {
    page.data[0] = 13;
    pager.allocate();
    pager.flush();
  });
  t.expect('pages written', () => disk.log, [1, 3, 4]);
  t.expect('disk.pageCount()', () => disk.pageCount(), 4);
  t.expect('page count in the header', () => getU32(disk.bytes(), 28), 4);
  t.expect('disk page 3, byte 0', () => disk.read(3)[0], 13);
});

test('free puts pages on the free list', (t, P) => {
  const pager = new P.Pager(file(6), 16);
  t.expect('free(1) throws', () => throws(() => pager.free(1)), true);
  t.expect('free(0) throws', () => throws(() => pager.free(0)), true);
  t.expect('free(7) throws', () => throws(() => pager.free(7)), true);
  t.expect('free list', () => freeList(pager), { count: 0, trunks: [] });
  t.do('free(3)', () => pager.free(3), () => freeList(pager));
  t.expect('free list', () => freeList(pager), { count: 1, trunks: [[3, []]] });
  t.expect('page 3 is blank but for the trunk header', () => pager.page(3).data.every(b => b === 0), true);
  t.do('free(5)', () => pager.free(5), () => freeList(pager));
  t.do('free(4)', () => pager.free(4), () => freeList(pager));
  t.expect('free list', () => freeList(pager), { count: 3, trunks: [[3, [5, 4]]] });
  t.expect('page 5 is blank', () => pager.page(5).data.every(b => b === 0), true);
  t.expect('isDirty(1), the header changed', () => pager.isDirty(1), true);
  t.expect('isDirty(3), the trunk changed', () => pager.isDirty(3), true);
  t.expect('pageCount does not shrink', () => pager.pageCount, 6);
});

test('A trunk that gains or loses a leaf is dirty', (t, P) => {
  const disk = file(6);
  const pager = new P.Pager(disk, 16);
  t.do('free(3); flush()', () => { pager.free(3); pager.flush(); }, () => freeList(pager));
  t.expect('isDirty(3), the trunk, after flush', () => pager.isDirty(3), false);
  t.do('free(5)', () => pager.free(5), () => freeList(pager));
  t.expect('isDirty(3): the trunk gained a leaf', () => pager.isDirty(3), true);
  t.do('flush(); allocate()', () => { pager.flush(); pager.allocate(); }, () => freeList(pager));
  t.expect('isDirty(3): the trunk lost the leaf', () => pager.isDirty(3), true);
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 16)', () => { again = new P.Pager(disk, 16); }, () => freeList(again));
  t.expect('free list, read back', () => freeList(again), { count: 1, trunks: [[3, []]] });
});

test('allocate takes free pages before growing the file', (t, P) => {
  const pager = new P.Pager(file(6), 16);
  t.do('free(3); free(5); free(4)', () => { pager.free(3); pager.free(5); pager.free(4); }, () => freeList(pager));
  const numbers: number[] = [];
  for (let k = 0; k < 4; k++) {
    t.do('allocate()', () => { numbers.push(pager.allocate().number); }, () => freeList(pager));
  }
  t.expect('the pages allocated', () => numbers, [4, 5, 3, 7]);
  t.expect('free list', () => freeList(pager), { count: 0, trunks: [] });
  t.expect('pageCount', () => pager.pageCount, 7);
});

test('A page taken from the free list comes back blank', (t, P) => {
  const disk = file(3);
  const pager = new P.Pager(disk, 16);
  t.do('page(3).data.fill(7); markDirty; flush(); free(3); free(2)', () => {
    const three = pager.page(3);
    three.data.fill(7);
    pager.markDirty(three);
    pager.flush();
    pager.free(3);
    pager.free(2);
  }, () => freeList(pager));
  let page!: Page;
  t.do('page = allocate()', () => { page = pager.allocate(); }, () => freeList(pager));
  t.expect('page.number', () => page.number, 2);
  t.do('page = allocate()', () => { page = pager.allocate(); }, () => freeList(pager));
  t.expect('page.number', () => page.number, 3);
  t.expect('the page is blank', () => page.data.every(b => b === 0), true);
});

test('A full trunk starts a new one', (t, P) => {
  const pager = new P.Pager(file(1), 16);
  t.do('allocate() 1,018 times; flush()', () => {
    for (let k = 0; k < 1018; k++) pager.allocate();
    pager.flush();
  });
  t.do('free(2), free(3), …, free(1019)', () => {
    for (let n = 2; n <= 1019; n++) pager.free(n);
  }, () => freeList(pager));
  // 1,016 leaves per trunk: the page size / 4 - 8.
  t.expect('free list', () => freeList(pager), { count: 1018, trunks: [[1019, []], [2, [3, 4, 5, -1, 1017, 1018]]] });
  t.expect('the old trunk has 1,016 leaves', () => getU32(pager.page(2).data, 4), 1016);
  t.do('allocate()', () => { pager.allocate(); }, () => freeList(pager));
  t.expect('free list', () => freeList(pager), { count: 1017, trunks: [[2, [3, 4, 5, -1, 1017, 1018]]] });
});

test('With room for one page, allocate still updates page 1', (t, P) => {
  const disk = file(6);
  t.do('with room for 1 page: free(3); free(5); flush()', () => {
    const pager = new P.Pager(disk, 1);
    pager.free(3);
    pager.free(5);
    pager.flush();
  });
  t.do('a new pager with room for 1 page: allocate(); flush()', () => {
    const pager = new P.Pager(disk, 1);
    pager.allocate();
    pager.flush();
  });
  let again!: Pager;
  t.do('again = new Pager(disk, 16)', () => { again = new P.Pager(disk, 16); }, () => freeList(again));
  t.expect('free list, read back', () => freeList(again), { count: 1, trunks: [[3, []]] });
});

test('A page marked dirty after it left the cache comes back', (t, P) => {
  const disk = file(3);
  const pager = new P.Pager(disk, 1);
  let two!: Page;
  t.do('two = page(2); page(3)', () => { two = pager.page(2); pager.page(3); }, () => pager.cachedPages());
  t.do('two.data[5] = 99; markDirty(two)', () => { two.data[5] = 99; pager.markDirty(two); }, () => pager.cachedPages());
  t.expect('cachedPages() has 2', () => pager.cachedPages().includes(2), true);
  t.do('flush()', () => pager.flush());
  t.expect('disk page 2, byte 5', () => disk.read(2)[5], 99);
});

test('The object marked dirty is the one that is written', (t, P) => {
  const disk = file(4);
  const pager = new P.Pager(disk, 1);
  let old!: Page;
  t.do('old = page(2); page(3); page(2) again, read from the disk as another object', () => {
    old = pager.page(2);
    pager.page(3);
    pager.page(2);
  }, () => pager.cachedPages());
  t.do('old.data[5] = 99; markDirty(old)', () => { old.data[5] = 99; pager.markDirty(old); }, () => pager.cachedPages());
  t.expect('page(2) === old', () => pager.page(2) === old, true);
  t.do('flush()', () => pager.flush());
  t.expect('disk page 2, byte 5', () => disk.read(2)[5], 99);
});

test('What was flushed is there for a new pager', (t, P) => {
  const disk = file(1);
  t.do('allocate 4 pages, write in them, free 2 of them, flush()', () => {
    const pager = new P.Pager(disk, 2);
    for (let k = 0; k < 4; k++) {
      const page = pager.allocate();
      page.data[100] = page.number;
    }
    pager.free(3);
    pager.free(4);
    pager.flush();
  });
  let again!: Pager;
  t.do('again = new Pager(disk, 2)', () => { again = new P.Pager(disk, 2); }, () => freeList(again));
  t.expect('pageCount', () => again.pageCount, 5);
  t.expect('page(5).data[100]', () => again.page(5).data[100], 5);
  t.expect('free list', () => freeList(again), { count: 2, trunks: [[3, [4]]] });
  t.expect('allocate().number', () => again.allocate().number, 4);
});
