// Shared index tests. Each test builds a -shm in memory with ShmFile; attach('A') and
// attach('B') are two processes that see the same bytes and hold their own locks.

// The page number stored for the frame at `position` of a block, and the value in hash slot `slot`.
function listAt(bytes: Uint8Array, block: number, position: number): number {
  return getU32LE(bytes, (block === 0 ? SHM_HEADER : 0) + 4 * (position - 1));
}

function slotAt(bytes: Uint8Array, slot: number): number {
  return getU16LE(bytes, SHM_HASH + 2 * slot);
}

function markOf(shm: Shm, i: number): number {
  return getU32LE(shm.block(0), ShmInfo.READ_MARK + 4 * i);
}

// A -shm as a reader finds it: the header written by the reference, backfill and the read marks.
function prepared(frames: number, backfill: number, marks: number[]): ShmFile {
  const file = new ShmFile();
  const shm = file.attach('setup');
  shmWriteHeader(shm, { change: 1, bigEndian: true, frames, pages: 3, checksum: [1, 2], salt1: 10, salt2: 20 });
  putU32LE(shm.block(0), ShmInfo.BACKFILL, backfill);
  marks.forEach((m, i) => putU32LE(shm.block(0), ShmInfo.READ_MARK + 4 * i, m));
  return file;
}

const NONE = SHM_NOT_USED;

const SAMPLE: WalIndexHeader = { change: 7, bigEndian: true, frames: 12, pages: 5, checksum: [1, 2], salt1: 0x11223344, salt2: 0x55667788 };

// Bytes 0 to 47 of a -shm that /usr/bin/sqlite3 wrote after two commits.
const FROM_SQLITE = [
  0x18, 0xe2, 0x2d, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x10,
  0x04, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x0c, 0x58, 0x7a, 0x98, 0xe3, 0xa3, 0xa8, 0xf4,
  0x2e, 0x58, 0x1d, 0x37, 0xf7, 0xf7, 0x74, 0x6e, 0xa2, 0xb3, 0xd2, 0xe2, 0xad, 0x33, 0x2e, 0x32,
];

test('shmAppend stores the page and a hash slot that points to it', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 1, 2)', () => P.shmAppend(shm, 1, 2));
  t.expect('page of frame 1, at byte 136 of block 0', () => listAt(shm.block(0), 0, 1), 2);
  t.expect('hash slot (2 × 383) & 8191 = 766', () => slotAt(shm.block(0), 766), 1);
  t.do('shmAppend(shm, 2, 7)', () => P.shmAppend(shm, 2, 7));
  t.expect('page of frame 2, at byte 140', () => listAt(shm.block(0), 0, 2), 7);
  t.expect('hash slot (7 × 383) & 8191 = 2681', () => slotAt(shm.block(0), 2681), 2);
});

test('A taken slot moves to the next one', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 1, 5): slot (5 × 383) & 8191 = 1915', () => P.shmAppend(shm, 1, 5));
  t.do('shmAppend(shm, 2, 8197): 8197 × 383 lands on 1915 too', () => P.shmAppend(shm, 2, 8197));
  t.do('shmAppend(shm, 3, 5): page 5 again', () => P.shmAppend(shm, 3, 5));
  t.expect('slots 1915, 1916 and 1917', () => [1915, 1916, 1917].map(s => slotAt(shm.block(0), s)), [1, 2, 3]);
  t.expect('slot 1918 is still empty', () => slotAt(shm.block(0), 1918), 0);
});

test('Frame 4063 starts block 1', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 4062, 7): the last frame of block 0', () => P.shmAppend(shm, 4062, 7));
  t.expect('its page, at byte 136 + 4 × 4061 = 16380', () => getU32LE(shm.block(0), 16380), 7);
  t.do('shmAppend(shm, 4063, 9)', () => P.shmAppend(shm, 4063, 9));
  t.expect('its page, at byte 0 of block 1', () => listAt(shm.block(1), 1, 1), 9);
  t.expect('slot (9 × 383) & 8191 = 3447 of block 1 holds position 1', () => slotAt(shm.block(1), 3447), 1);
  t.expect('block 0 has no slot for page 9', () => slotAt(shm.block(0), 3447), 0);
  t.do('shmAppend(shm, 8158, 4): the last frame of block 1', () => P.shmAppend(shm, 8158, 4));
  t.expect('its page, at byte 4 × 4095 of block 1', () => listAt(shm.block(1), 1, 4096), 4);
});

test('The first frame of a block wipes what an older log left there', (t, P) => {
  const shm = new ShmFile().attach('A');
  shmWriteHeader(shm, SAMPLE);
  for (const [frame, page] of [[1, 2], [2, 3], [3, 2]]) shmAppend(shm, frame, page);
  t.do('an old log left frames 1 to 3; the new log starts: shmAppend(shm, 1, 4)', () => P.shmAppend(shm, 1, 4));
  t.expect('the pages of frames 1, 2 and 3', () => [1, 2, 3].map(p => listAt(shm.block(0), 0, p)), [4, 0, 0]);
  t.expect('the slots of page 2 (766, 767) and page 3 (1149)', () => [766, 767, 1149].map(s => slotAt(shm.block(0), s)), [0, 0, 0]);
  t.expect('the slot of page 4 (1532)', () => slotAt(shm.block(0), 1532), 1);
  t.expect('the header at the start of block 0 is untouched', () => shmReadHeader(shm), SAMPLE);
});

test('shmFind gives the newest frame from min to max', (t, P) => {
  const shm = new ShmFile().attach('A');
  for (const [frame, page] of [[1, 2], [2, 3], [3, 2], [4, 2], [5, 8194]]) shmAppend(shm, frame, page);
  t.expect('shmFind(shm, 2, 1, 5)', () => P.shmFind(shm, 2, 1, 5), 4);
  t.expect('shmFind(shm, 2, 1, 3)', () => P.shmFind(shm, 2, 1, 3), 3);
  t.expect('shmFind(shm, 2, 1, 2)', () => P.shmFind(shm, 2, 1, 2), 1);
  t.expect('shmFind(shm, 3, 1, 5)', () => P.shmFind(shm, 3, 1, 5), 2);
  t.expect('shmFind(shm, 8194, 1, 5): shares slot 766 with page 2', () => P.shmFind(shm, 8194, 1, 5), 5);
  t.expect('shmFind(shm, 9, 1, 5): not in the log', () => P.shmFind(shm, 9, 1, 5), 0);
  t.expect('shmFind(shm, 2, 2, 2): frame 2 holds page 3', () => P.shmFind(shm, 2, 2, 2), 0);
  t.expect('shmFind(shm, 2, 5, 5)', () => P.shmFind(shm, 2, 5, 5), 0);
  t.expect('shmFind(shm, 2, 4, 4)', () => P.shmFind(shm, 2, 4, 4), 4);
  t.expect('shmFind(shm, 3, 3, 5): frame 2 was already copied', () => P.shmFind(shm, 3, 3, 5), 0);
});

test('shmFind looks in the newer block first', (t, P) => {
  const shm = new ShmFile().attach('A');
  for (const [frame, page] of [[1, 2], [2, 3], [4063, 2], [4064, 6]]) shmAppend(shm, frame, page);
  t.expect('shmFind(shm, 2, 1, 4064)', () => P.shmFind(shm, 2, 1, 4064), 4063);
  t.expect('shmFind(shm, 2, 1, 4062)', () => P.shmFind(shm, 2, 1, 4062), 1);
  t.expect('shmFind(shm, 3, 1, 4064): only in block 0', () => P.shmFind(shm, 3, 1, 4064), 2);
  t.expect('shmFind(shm, 6, 1, 4064)', () => P.shmFind(shm, 6, 1, 4064), 4064);
  t.expect('shmFind(shm, 2, 4064, 4064)', () => P.shmFind(shm, 2, 4064, 4064), 0);
  t.expect('shmFind(shm, 3, 4063, 4064): block 0 is before min', () => P.shmFind(shm, 3, 4063, 4064), 0);
});

test('shmWriteHeader writes the same 48 bytes twice', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmWriteHeader(shm, { change: 7, bigEndian: true, frames: 12, pages: 5, checksum: [1, 2], salt1: 0x11223344, salt2: 0x55667788 })',
    () => P.shmWriteHeader(shm, SAMPLE));
  const b = shm.block(0);
  t.expect('version, change, written, big-endian, page size', () => [getU32LE(b, 0), getU32LE(b, 8), b[12], b[13], getU16LE(b, 14)], [3007000, 7, 1, 1, 4096]);
  t.expect('frames, pages and the checksum, little-endian', () => [getU32LE(b, 16), getU32LE(b, 20), getU32LE(b, 24), getU32LE(b, 28)], [12, 5, 1, 2]);
  t.expect('bytes 32 to 39: the salts as in the -wal', () => [...b.slice(32, 40)], [0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88]);
  const sum = walChecksum(b, 0, 40, [0, 0], false);
  t.expect('bytes 40 to 47: the checksum of bytes 0 to 39', () => [getU32LE(b, 40), getU32LE(b, 44)], sum);
  t.expect('copy 2 (bytes 48 to 95) equals copy 1', () => b.slice(48, 96).join() === b.slice(0, 48).join(), true);
  t.do('shmWriteHeader again, with bigEndian: false', () => P.shmWriteHeader(shm, { ...SAMPLE, bigEndian: false }));
  t.expect('byte 13', () => b[13], 0);
});

test('The second copy goes in first', (t, P) => {
  const order: number[] = [];
  class Watched extends Uint8Array {
    set(source: ArrayLike<number>, at?: number): void {
      order.push(at ?? 0);
      super.set(source, at);
    }
  }
  const block = new Watched(SHM_BLOCK);
  const shm: Shm = { block: () => block, locks: new ShmFile().attach('A').locks };
  t.do('shmWriteHeader(shm, header)', () => P.shmWriteHeader(shm, SAMPLE));
  t.expect('where each copy was set in block 0, in order', () => order, [48, 0]);
});

test('Copy 1 does not change before copy 2 is whole', (t, P) => {
  const seen: number[][] = [];
  class Watched extends Uint8Array {
    set(source: ArrayLike<number>, at?: number): void {
      seen.push([at ?? 0, getU32LE(this, 16), getU32LE(this, 64)]);
      super.set(source, at);
    }
  }
  const block = new Watched(SHM_BLOCK);
  const shm: Shm = { block: () => block, locks: new ShmFile().attach('A').locks };
  t.do('shmWriteHeader(shm, header) with frames: 12', () => P.shmWriteHeader(shm, SAMPLE));
  seen.length = 0;
  t.do('shmWriteHeader(shm, header) with frames: 15', () => P.shmWriteHeader(shm, { ...SAMPLE, change: 8, frames: 15 }));
  t.expect('at each set: [where, frames in copy 1, frames in copy 2]', () => seen, [[48, 12, 12], [0, 12, 15]]);
});

test('shmReadHeader reads what was written, and one sqlite3 wrote', (t, P) => {
  const shm = new ShmFile().attach('A');
  shmWriteHeader(shm, SAMPLE);
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm), SAMPLE);
  t.do('put 96 bytes from a -shm of /usr/bin/sqlite3 in block 0', () => {
    shm.block(0).set(FROM_SQLITE, 0);
    shm.block(0).set(FROM_SQLITE, 48);
  });
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm),
    { change: 3, bigEndian: false, frames: 4, pages: 2, checksum: [0x987a580c, 0xf4a8a3e3], salt1: 0x2e581d37, salt2: 0xf7f7746e });
});

test('A header being written, or never written, reads as null', (t, P) => {
  const shm = new ShmFile().attach('A');
  shmWriteHeader(shm, SAMPLE);
  t.expect('a whole header', () => P.shmReadHeader(shm) !== null, true);
  t.do('a writer stopped between the copies: copy 2 says 13 frames, copy 1 still 12', () => putU32LE(shm.block(0), 48 + 16, 13));
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm), null);
  t.do('both copies say 13 frames, with the old checksum', () => putU32LE(shm.block(0), 16, 13));
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm), null);
  t.expect('shmReadHeader of a -shm nobody wrote', () => P.shmReadHeader(new ShmFile().attach('A')), null);
  for (const at of [40, 44]) {
    const sum = new ShmFile().attach('A');
    shmWriteHeader(sum, SAMPLE);
    for (const copy of [0, 48]) sum.block(0)[copy + at] ^= 1;
    t.expect(`shmReadHeader with byte ${at} changed in both copies`, () => P.shmReadHeader(sum), null);
  }
  for (const at of [48, 95]) {
    const half = new ShmFile().attach('A');
    shmWriteHeader(half, SAMPLE);
    half.block(0)[at] ^= 1;
    t.expect(`shmReadHeader with byte ${at} changed, in copy 2`, () => P.shmReadHeader(half), null);
  }
});

test('With everything copied, a reader takes mark 0', (t, P) => {
  const file = prepared(6, 6, [0, 6, NONE, NONE, NONE]);
  const a = file.attach('A');
  t.expect('shmBeginRead(a, 6)', () => P.shmBeginRead(a, 6), 0);
  t.expect('who holds READ 0', () => file.held(WAL_READ_LOCK(0)), ['A']);
  t.expect('nothing else is held', () => [1, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).length), [0, 0, 0, 0]);
  t.expect('shmBeginRead(b, 6) when backfill is 8, past its frames: the file has pages it must not see',
    () => P.shmBeginRead(prepared(8, 8, [0, 6, NONE, NONE, NONE]).attach('B'), 6), 1);
});

test('A reader moves a free mark up to its frames', (t, P) => {
  const file = prepared(5, 2, [0, NONE, NONE, NONE, NONE]);
  const a = file.attach('A');
  t.expect('shmBeginRead(a, 5)', () => P.shmBeginRead(a, 5), 1);
  t.expect('mark 1', () => markOf(a, 1), 5);
  t.expect('who holds READ 1', () => file.held(WAL_READ_LOCK(1)), ['A']);
  t.expect('READ 0 and the other marks are free', () => [0, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).length), [0, 0, 0, 0]);
});

test('Readers at the same frame share a mark', (t, P) => {
  const file = prepared(5, 2, [0, NONE, NONE, NONE, NONE]);
  const a = file.attach('A');
  const b = file.attach('B');
  t.expect('shmBeginRead(a, 5)', () => P.shmBeginRead(a, 5), 1);
  t.expect('shmBeginRead(b, 5)', () => P.shmBeginRead(b, 5), 1);
  t.expect('who holds READ 1', () => file.held(WAL_READ_LOCK(1)), ['A', 'B']);
  t.expect('marks 2 to 4 are still unused', () => [2, 3, 4].map(i => markOf(a, i)), [NONE, NONE, NONE]);
});

test('A mark someone reads with does not move', (t, P) => {
  const file = prepared(5, 2, [0, NONE, NONE, NONE, NONE]);
  const a = file.attach('A');
  const b = file.attach('B');
  t.expect('shmBeginRead(a, 5)', () => P.shmBeginRead(a, 5), 1);
  t.do('another process commits frames 6 to 8', () => {
    shmWriteHeader(a, { change: 2, bigEndian: true, frames: 8, pages: 3, checksum: [1, 2], salt1: 10, salt2: 20 });
  });
  t.expect('shmBeginRead(b, 8)', () => P.shmBeginRead(b, 8), 2);
  t.expect('marks 1 and 2', () => [markOf(a, 1), markOf(a, 2)], [5, 8]);
  t.expect('who holds READ 1 and READ 2', () => [file.held(WAL_READ_LOCK(1)), file.held(WAL_READ_LOCK(2))], [['A'], ['B']]);
});

test('With every mark held, a reader shares the largest one it may use', (t, P) => {
  const file = prepared(9, 2, [0, 5, 6, 8, 12]);
  for (const [owner, i] of [['C', 1], ['D', 2], ['E', 3], ['F', 4]] as [string, number][]) file.attach(owner).locks.shared(WAL_READ_LOCK(i));
  const a = file.attach('A');
  t.expect('shmBeginRead(a, 9): mark 4 is 12, past the log', () => P.shmBeginRead(a, 9), 3);
  t.expect('marks 1 to 4 did not change', () => [1, 2, 3, 4].map(i => markOf(a, i)), [5, 6, 8, 12]);
  t.expect('who holds READ 3', () => file.held(WAL_READ_LOCK(3)), ['A', 'E']);
  const uneven = prepared(9, 2, [0, 8, 5, NONE, NONE]);
  const busy = uneven.attach('B');
  for (let i = 1; i <= 4; i++) busy.locks.shared(WAL_READ_LOCK(i));
  t.expect('shmBeginRead(c, 9): marks 1 to 4 are 8, 5, not used and not used', () => P.shmBeginRead(uneven.attach('C'), 9), 1);
  const past = prepared(9, 2, [0, 12, 13, 14, NONE]);
  const newer = past.attach('B');
  for (let i = 1; i <= 4; i++) newer.locks.shared(WAL_READ_LOCK(i));
  t.expect('shmBeginRead(d, 9): every mark is held and past the log', () => P.shmBeginRead(past.attach('D'), 9), -1);
});

test('Mark 4 counts like the others', (t, P) => {
  const file = prepared(9, 2, [0, 5, 6, 8, 9]);
  for (let i = 1; i <= 4; i++) file.attach('B').locks.shared(WAL_READ_LOCK(i));
  t.expect('shmBeginRead(a, 9): marks 1 to 4 are held at 5, 6, 8 and 9', () => P.shmBeginRead(file.attach('A'), 9), 4);
  const last = prepared(9, 2, [0, 5, 6, 8, NONE]);
  for (let i = 1; i <= 3; i++) last.attach('B').locks.shared(WAL_READ_LOCK(i));
  const a = last.attach('A');
  t.expect('shmBeginRead(a, 9): marks 1 to 3 are held, and only mark 4 can move', () => P.shmBeginRead(a, 9), 4);
  t.expect('mark 4', () => markOf(a, 4), 9);
});

test('A mark locked alone by someone else means try again', (t, P) => {
  const file = prepared(6, 6, [0, 6, NONE, NONE, NONE]);
  const a = file.attach('A');
  const checkpointer = file.attach('B');
  t.expect('shmBeginRead(a, 6)', () => P.shmBeginRead(a, 6), 0);
  a.locks.unlock(WAL_READ_LOCK(0));
  t.do('B locks READ 0 alone, as a checkpoint copying into the file does', () => checkpointer.locks.exclusive(WAL_READ_LOCK(0)));
  t.expect('shmBeginRead(a, 6)', () => P.shmBeginRead(a, 6), -1);
  t.do('B lets READ 0 go and locks READ 1 to READ 4 alone', () => {
    checkpointer.locks.unlock(WAL_READ_LOCK(0));
    for (let i = 1; i <= 4; i++) checkpointer.locks.exclusive(WAL_READ_LOCK(i));
  });
  t.expect('shmBeginRead(a, 9)', () => P.shmBeginRead(a, 9), -1);
  t.expect('A holds nothing after giving up', () => [0, 1, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).includes('A')), [false, false, false, false, false]);
});

test('After the last slot comes the first', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 1, 385): slot (385 × 383) & 8191 = 8191', () => P.shmAppend(shm, 1, 385));
  t.do('shmAppend(shm, 2, 385): 8191 is taken', () => P.shmAppend(shm, 2, 385));
  t.expect('slots 8191, 0 and 1', () => [8191, 0, 1].map(s => slotAt(shm.block(0), s)), [1, 2, 0]);
  t.expect('shmFind(shm, 385, 1, 2)', () => P.shmFind(shm, 385, 1, 2), 2);
});

test('A mark that moved before it was locked means try again', (t, P) => {
  t.expect('shmBeginRead(a, 5) with nobody in the way', () => P.shmBeginRead(prepared(5, 2, [0, 5, NONE, NONE, NONE]).attach('A'), 5), 1);
  const file = prepared(5, 2, [0, 5, NONE, NONE, NONE]);
  const a = file.attach('A');
  // Another process gets in at the worst moment: right before A's shared lock is granted.
  const raced: Shm = {
    block: i => a.block(i),
    locks: {
      shared: lock => {
        if (lock === WAL_READ_LOCK(1)) putU32LE(a.block(0), ShmInfo.READ_MARK + 4, 9);
        return a.locks.shared(lock);
      },
      exclusive: lock => a.locks.exclusive(lock),
      unlock: lock => a.locks.unlock(lock),
    },
  };
  t.expect('shmBeginRead(a, 5), while another process moves mark 1 from 5 to 9', () => P.shmBeginRead(raced, 5), -1);
  t.expect('who holds READ 1', () => file.held(WAL_READ_LOCK(1)), []);
});
