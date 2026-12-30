// Snapshot tests. Two or three connections share one Wal; the commits are written by the
// reference walAppend, and what a reader sees is the frame walFind gives for its mark.

function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

function commit(wal: Wal, page: number, fill: number): void {
  walAppend(wal, [{ page, data: pageOf(fill) }], Math.max(page, wal.dbSize));
}

// The fill byte of `page` as a reader with this snapshot sees it, or 0 when it is not in the log.
function seen(wal: Wal, snapshot: Snapshot, page: number): number {
  const frame = walFind(wal, page, snapshot.mark);
  return frame === 0 ? 0 : wal.frameData(frame)[0];
}

// The name and message of the error an action throws, or null.
function failure(action: () => unknown): string | null {
  try {
    action();
    return null;
  } catch (e: any) {
    if (__tests.isMistake(e)) throw e;
    return e instanceof BusyError ? `BusyError: ${e.message}` : String(e?.message ?? e);
  }
}

test('beginRead takes the last commit as its mark', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  commit(wal, 3, 30);
  let a: Snapshot | null = null;
  t.do('a = beginRead(wal)', () => { a = P.beginRead(wal); });
  t.expect('a.mark', () => a!.mark, 2);
  t.expect('wal.readers holds a', () => wal.readers.length === 1 && wal.readers[0] === a, true);
  let b: Snapshot | null = null;
  t.do('b = beginRead(wal)', () => { b = P.beginRead(wal); });
  t.expect('two readers, two different objects', () => wal.readers.length === 2 && a !== b, true);
});

test('A reader keeps seeing the database as it was', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  let reader: Snapshot | null = null;
  t.do('reader = beginRead(wal)', () => { reader = P.beginRead(wal); });
  t.do('another connection commits page 2 filled with 21, then page 3 with 31', () => {
    commit(wal, 2, 21);
    commit(wal, 3, 31);
  });
  t.expect('page 2 as the reader sees it', () => seen(wal, reader!, 2), 20);
  t.expect('page 3 as the reader sees it: from the database file', () => seen(wal, reader!, 3), 0);
  t.expect('page 2 for a reader that begins now', () => seen(wal, P.beginRead(wal), 2), 21);
});

test('endRead takes out that reader and no other', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  const a = P.beginRead(wal);
  const b = P.beginRead(wal);
  const c = P.beginRead(wal);
  t.do('endRead(wal, b)', () => P.endRead(wal, b));
  t.expect('wal.readers is a and c', () => wal.readers.length === 2 && wal.readers[0] === a && wal.readers[1] === c, true);
  t.do('endRead(wal, b) again', () => P.endRead(wal, b));
  t.expect('readers left', () => wal.readers.length, 2);
  t.do('endRead(wal, { mark: 1 })', () => P.endRead(wal, { mark: 1 }));
  t.expect('readers left: a copy is not the reader', () => wal.readers.length, 2);
});

test('Only one connection writes at a time', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  const a = P.beginRead(wal);
  const b = P.beginRead(wal);
  t.expect('beginWrite(wal, a)', () => failure(() => P.beginWrite(wal, a)), null);
  t.expect('wal.writer is a', () => wal.writer === a, true);
  t.expect('beginWrite(wal, b)', () => failure(() => P.beginWrite(wal, b)), 'BusyError: database is locked');
  t.expect('wal.writer is still a', () => wal.writer === a, true);
  t.expect('beginWrite(wal, a) again', () => failure(() => P.beginWrite(wal, a)), null);
});

test('endWrite lets the next writer in', (t, P) => {
  const wal = new Wal();
  const a = P.beginRead(wal);
  const b = P.beginRead(wal);
  t.do('beginWrite(wal, a)', () => P.beginWrite(wal, a));
  t.do('endWrite(wal, b)', () => P.endWrite(wal, b));
  t.expect('wal.writer: b was not the writer, nothing changes', () => wal.writer === a, true);
  t.do('endWrite(wal, a)', () => P.endWrite(wal, a));
  t.expect('wal.writer', () => wal.writer, null);
  t.expect('beginWrite(wal, b)', () => failure(() => P.beginWrite(wal, b)), null);
  t.expect('wal.readers: a stopped writing, and still reads', () => [wal.readers.length, wal.readers.includes(a), wal.readers.includes(b)], [2, true, true]);
});

test('A writer must start from the newest commit', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  const old = P.beginRead(wal);
  t.do('another connection commits page 3', () => commit(wal, 3, 30));
  t.expect('beginWrite(wal, old)', () => failure(() => P.beginWrite(wal, old)), 'BusyError: database is locked');
  t.expect('wal.writer', () => wal.writer, null);
  const fresh = P.beginRead(wal);
  t.expect('beginWrite(wal, fresh)', () => failure(() => P.beginWrite(wal, fresh)), null);
});

test('A checkpoint stops at the oldest reader', (t, P) => {
  const wal = new Wal();
  t.expect('checkpointLimit of an empty log', () => P.checkpointLimit(wal), 0);
  commit(wal, 2, 20);
  commit(wal, 2, 21);
  t.expect('checkpointLimit with no readers', () => P.checkpointLimit(wal), 2);
  const a = P.beginRead(wal);
  commit(wal, 2, 22);
  const b = P.beginRead(wal);
  commit(wal, 3, 30);
  t.expect('checkpointLimit with readers at 2 and 3', () => P.checkpointLimit(wal), 2);
  t.do('endRead(wal, a)', () => P.endRead(wal, a));
  t.expect('checkpointLimit with a reader at 3', () => P.checkpointLimit(wal), 3);
  t.do('endRead(wal, b)', () => P.endRead(wal, b));
  t.expect('checkpointLimit with no readers', () => P.checkpointLimit(wal), 4);
});

test('The smallest mark is by number, and it can be 0', (t, P) => {
  const wal = new Wal();
  const early = P.beginRead(wal);
  commit(wal, 2, 20);
  commit(wal, 2, 21);
  t.expect('checkpointLimit with a reader that began on the empty log', () => P.checkpointLimit(wal), 0);
  P.beginRead(wal);
  t.do('endRead(wal, early)', () => P.endRead(wal, early));
  t.do('commit until frame 10', () => { for (let f = 3; f <= 10; f++) commit(wal, 3, f); });
  P.beginRead(wal);
  commit(wal, 3, 11);
  t.expect('checkpointLimit with readers at 2 and 10', () => P.checkpointLimit(wal), 2);
});

test('A checkpoint up to the limit never takes a page from under a reader', (t, P) => {
  const disk = new Disk();
  for (let n = 1; n <= 3; n++) disk.write(n, pageOf(n));
  const wal = new Wal();
  commit(wal, 2, 20);
  const reader = P.beginRead(wal);
  commit(wal, 2, 21);
  t.do('walCheckpoint(wal, disk, checkpointLimit(wal))', () => walCheckpoint(wal, disk, P.checkpointLimit(wal)));
  t.expect('page 2 in the database file', () => disk.peek(2)[0], 20);
  t.expect('page 2 as the reader sees it', () => seen(wal, reader, 2), 20);
  t.expect('frames in the log', () => wal.frames, 2);
  t.do('endRead(wal, reader), then walCheckpoint(wal, disk, checkpointLimit(wal))', () => {
    P.endRead(wal, reader);
    walCheckpoint(wal, disk, P.checkpointLimit(wal));
  });
  t.expect('page 2 in the database file', () => disk.peek(2)[0], 21);
  t.expect('frames in the log: it started over', () => wal.frames, 0);
});
