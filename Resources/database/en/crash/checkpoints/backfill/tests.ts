// Checkpoint tests. The database file is a Disk whose pages are filled with one byte each, the log
// is written by the reference walAppend, and every write and sync of the disk is recorded.

function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

// A database file of `count` pages, page n filled with the byte n.
function diskOf(count: number): Disk {
  const disk = new Disk();
  for (let n = 1; n <= count; n++) disk.write(n, pageOf(n));
  return disk;
}

// Appends one commit per entry: { 2: 21 } writes page 2 filled with 21.
function commit(wal: Wal, pages: Record<number, number>, dbSize: number): void {
  walAppend(wal, Object.entries(pages).map(([page, fill]) => ({ page: Number(page), data: pageOf(fill) })), dbSize);
}

// The fill byte of each page of the disk, read without counting as reads.
function fills(disk: Disk): number[] {
  return Array.from({ length: disk.pageCount() }, (_, i) => disk.peek(i + 1)[0]);
}

// What happens to the disk from now on: 'w2' for a write of page 2, 'sync' for a sync.
function watch(disk: Disk): string[] {
  const seen: string[] = [];
  const write = disk.write.bind(disk);
  const sync = disk.sync.bind(disk);
  disk.write = (n: number, data: Uint8Array) => {
    seen.push('w' + n);
    write(n, data);
  };
  disk.sync = () => {
    seen.push('sync');
    sync();
  };
  return seen;
}

test('The newest version of each page goes back to the database file', (t, P) => {
  const disk = diskOf(4);
  const wal = new Wal();
  commit(wal, { 2: 21, 3: 31 }, 4);
  commit(wal, { 2: 22 }, 4);
  let copied = -1;
  t.do('walCheckpoint(wal, disk, 3)', () => { copied = P.walCheckpoint(wal, disk, 3); });
  t.expect('pages copied', () => copied, 2);
  t.expect('fill of pages 1 to 4', () => fills(disk), [1, 22, 31, 4]);
});

test('Pages go in page order, and the file grows one at a time', (t, P) => {
  const disk = diskOf(2);
  const wal = new Wal();
  commit(wal, { 4: 40 }, 4);
  commit(wal, { 3: 30, 2: 20 }, 4);
  const seen = watch(disk);
  t.do('walCheckpoint(wal, disk, 3)', () => P.walCheckpoint(wal, disk, 3));
  t.expect('what the disk saw', () => seen, ['w2', 'w3', 'w4', 'sync']);
  t.expect('fill of pages 1 to 4', () => fills(disk), [1, 20, 30, 40]);
});

test('Page order is by number: 2, then 9, then 10', (t, P) => {
  const disk = diskOf(12);
  const wal = new Wal();
  for (const page of [10, 2, 11, 9]) commit(wal, { [page]: page + 100 }, 12);
  const seen = watch(disk);
  t.do('walCheckpoint(wal, disk, 4)', () => P.walCheckpoint(wal, disk, 4));
  t.expect('what the disk saw', () => seen, ['w2', 'w9', 'w10', 'w11', 'sync']);
});

test('Nothing new to copy: no write and no sync', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 20 }, 3);
  const seen = watch(disk);
  t.expect('walCheckpoint(wal, disk, 1)', () => P.walCheckpoint(wal, disk, 1), 1);
  t.expect('what the disk saw', () => seen.join(' '), 'w2 sync');
  const quiet = new Wal();
  commit(quiet, { 2: 20 }, 3);
  quiet.readers.push({ mark: 1 });
  t.do('a log whose only frame was already copied: backfilled = 1', () => { quiet.backfilled = 1; });
  const later = watch(disk);
  t.expect('walCheckpoint(log, disk, 1)', () => P.walCheckpoint(quiet, disk, 1), 0);
  t.expect('what the disk saw', () => later.join(' '), '');
});

test('A limit below the end copies only what came before it', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  commit(wal, { 2: 22 }, 3);
  t.expect('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2), 2);
  t.expect('fill of pages 1 to 3', () => fills(disk), [1, 21, 31]);
  t.expect('wal.backfilled', () => wal.backfilled, 2);
  t.expect('wal.frames: the log was not started over', () => wal.frames, 3);
  t.expect('walFind(wal, 2, 3)', () => walFind(wal, 2, 3), 3);
});

test('A second checkpoint copies only the frames after backfilled', (t, P) => {
  const disk = diskOf(4);
  const wal = new Wal();
  commit(wal, { 2: 21, 3: 31 }, 4);
  commit(wal, { 4: 41 }, 4);
  t.expect('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2), 2);
  commit(wal, { 2: 22 }, 4);
  const seen = watch(disk);
  t.expect('walCheckpoint(wal, disk, 4)', () => P.walCheckpoint(wal, disk, 4), 2);
  t.expect('what the disk saw', () => seen, ['w2', 'w4', 'sync']);
  t.expect('fill of pages 1 to 4', () => fills(disk), [1, 22, 31, 41]);
});

test('When everything is copied and nobody reads, the log starts over', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  const before = { seq: wal.checkpointSeq, salt1: wal.salt1, salt2: wal.salt2 };
  t.do('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2));
  t.expect('frames, backfilled, index size and checksum', () => [wal.frames, wal.backfilled, wal.index.size, wal.checksum], [0, 0, 0, [0, 0]]);
  t.expect('checkpoint number: one more', () => wal.checkpointSeq, before.seq + 1);
  t.expect('salt 1: one more', () => wal.salt1, (before.salt1 + 1) >>> 0);
  t.expect('salt 2: a new one, from nextSalt()', () => wal.salt2 === __salt.seed && wal.salt2 !== before.salt2, true);
  t.expect('wal.dbSize stays', () => wal.dbSize, 3);
});

test('The disk is synced before the log starts over', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  const { salt1, salt2 } = wal;
  const seen: unknown[] = [];
  const sync = disk.sync.bind(disk);
  disk.sync = () => {
    seen.push([wal.frames, walFind(wal, 2, 2), walFind(wal, 3, 2), wal.salt1 === salt1 && wal.salt2 === salt2]);
    sync();
  };
  t.do('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2));
  t.expect('at the sync: wal.frames, the frames of pages 2 and 3, and whether the salts are the old ones', () => seen, [[2, 1, 2, true]]);
  t.expect('wal.frames at the end', () => wal.frames, 0);
});

test('With every page already copied, the log starts over once the reader leaves', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  wal.readers.push({ mark: 1 });
  t.expect('walCheckpoint(wal, disk, 1), with a reader', () => P.walCheckpoint(wal, disk, 1), 1);
  t.expect('wal.frames: the reader still uses the log', () => wal.frames, 1);
  t.do('the reader leaves', () => { wal.readers.length = 0; });
  t.expect('walCheckpoint(wal, disk, 1): nothing left to copy', () => P.walCheckpoint(wal, disk, 1), 0);
  t.expect('wal.frames, wal.backfilled', () => [wal.frames, wal.backfilled], [0, 0]);
});

test('A reader keeps the log from starting over', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  wal.readers.push({ mark: 1 });
  t.expect('walCheckpoint(wal, disk, 1)', () => P.walCheckpoint(wal, disk, 1), 1);
  t.expect('fill of pages 1 to 3', () => fills(disk), [1, 21, 3]);
  t.expect('frames and backfilled', () => [wal.frames, wal.backfilled], [1, 1]);
});

test('backfilled never goes back', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  wal.readers.push({ mark: 2 });
  t.do('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2));
  t.expect('wal.backfilled', () => wal.backfilled, 2);
  t.expect('walCheckpoint(wal, disk, 1)', () => P.walCheckpoint(wal, disk, 1), 0);
  t.expect('wal.backfilled', () => wal.backfilled, 2);
});

test('After starting over, the next commit writes a new header and old frames stop counting', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  commit(wal, { 2: 22 }, 3);
  t.do('walCheckpoint(wal, disk, 3)', () => P.walCheckpoint(wal, disk, 3));
  t.do('commit page 3 filled with 32', () => commit(wal, { 3: 32 }, 3));
  const reopened = () => walOpen(WalFile.fromBytes(wal.file.bytes()));
  t.expect('frames after walOpen of the file', () => reopened().frames, 1);
  t.expect('salt 1 in the new header', () => reopened().salt1, wal.salt1);
  t.expect('fill of pages 1 to 3', () => fills(disk), [1, 22, 31]);
});
