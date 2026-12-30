// WAL tests. Every log is a WalFile in memory, read back byte by byte; the expected checksums
// come from small words worked out by hand, then from the reference walChecksum.

function words(...values: number[]): Uint8Array {
  const bytes = new Uint8Array(values.length * 4);
  values.forEach((v, i) => putU32(bytes, i * 4, v));
  return bytes;
}

// A page of 4096 bytes, every byte `fill`, so a frame shows which version it holds.
function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

function u32(file: WalFile, offset: number): number {
  return getU32(file.read(offset, 4), 0);
}

// The 24-byte header of frame k: [page, commit, salt1, salt2, sum1, sum2].
function frameHeader(file: WalFile, k: number): number[] {
  const at = Wal.offset(k);
  return [0, 4, 8, 12, 16, 20].map(i => u32(file, at + i));
}

function frameFill(file: WalFile, k: number): number[] {
  const data = file.read(Wal.offset(k) + FRAME_HEADER, PAGE_SIZE);
  return [data[0], data[2048], data[4095]];
}

// The index of a Wal as plain pairs [page, frames], in page order.
function indexOf(wal: Wal): [number, number[]][] {
  return [...wal.index.entries()].sort((a, b) => a[0] - b[0]).map(([p, f]) => [p, [...f]]);
}

test('walChecksum adds the words two at a time', (t, P) => {
  t.expect('walChecksum([1, 2], 0, 8, [0, 0], BE)', () => P.walChecksum(words(1, 2), 0, 8, [0, 0], true), [1, 3]);
  t.expect('walChecksum([1, 2, 3, 4], 0, 16, [0, 0], BE)', () => P.walChecksum(words(1, 2, 3, 4), 0, 16, [0, 0], true), [7, 14]);
  t.expect('walChecksum([1, 2], 0, 8, [1, 3], BE)', () => P.walChecksum(words(1, 2), 0, 8, [1, 3], true), [5, 10]);
  t.expect('walChecksum([9, 9, 1, 2], 8, 8, [0, 0], BE)', () => P.walChecksum(words(9, 9, 1, 2), 8, 8, [0, 0], true), [1, 3]);
  t.expect('walChecksum([1, 2, 3, 4], 0, 8, [0, 0], BE)', () => P.walChecksum(words(1, 2, 3, 4), 0, 8, [0, 0], true), [1, 3]);
  t.expect('walChecksum([9, 9, 1, 2].subarray(8), 0, 8, [0, 0], BE)', () => P.walChecksum(words(9, 9, 1, 2).subarray(8), 0, 8, [0, 0], true), [1, 3]);
});

test('Each sum stays in 32 bits, and the byte order is a choice', (t, P) => {
  t.expect('walChecksum([0xffffffff, 0xffffffff], 0, 8, [0, 0], BE)', () => P.walChecksum(words(0xffffffff, 0xffffffff), 0, 8, [0, 0], true), [0xffffffff, 0xfffffffe]);
  t.expect('walChecksum([0x80000000, 0], 0, 8, [0x80000000, 5], BE)', () => P.walChecksum(words(0x80000000, 0), 0, 8, [0x80000000, 5], true), [5, 10]);
  t.expect('walChecksum([1, 2], 0, 8, [0, 0], LE)', () => P.walChecksum(words(1, 2), 0, 8, [0, 0], false), [0x01000000, 0x03000000]);
  t.expect('walChecksum([0x01020304, 0], 0, 8, [0, 0], LE)', () => P.walChecksum(words(0x01020304, 0), 0, 8, [0, 0], false), [0x04030201, 0x04030201]);
});

test('The first append writes the header', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2], 5)', () => P.walAppend(wal, [{ page: 2, data: pageOf(7) }], 5));
  t.expect('file size: 32 + 4120', () => wal.file.size, 32 + 4120);
  t.expect('magic, version, page size, checkpoint number', () => [0, 4, 8, 12].map(i => u32(wal.file, i)), [0x377f0683, 3007000, 4096, 0]);
  t.expect('salts at 16 and 20', () => [u32(wal.file, 16), u32(wal.file, 20)], [wal.salt1, wal.salt2]);
  t.expect('header checksum at 24 and 28', () => [u32(wal.file, 24), u32(wal.file, 28)], walChecksum(wal.file.read(0, 24), 0, 24, [0, 0], true));
});

test('The header keeps the checkpoint number and salts the Wal has', (t, P) => {
  const wal = new Wal();
  wal.checkpointSeq = 4;
  wal.salt1 = 0x11223344;
  wal.salt2 = 0xa0b0c0d0;
  t.do('walAppend(wal, [page 1], 1)', () => P.walAppend(wal, [{ page: 1, data: pageOf(1) }], 1));
  t.expect('bytes 12 to 23 of the header', () => [12, 16, 20].map(i => u32(wal.file, i)), [4, 0x11223344, 0xa0b0c0d0]);
  t.expect('salts of frame 1', () => frameHeader(wal.file, 1).slice(2, 4), [0x11223344, 0xa0b0c0d0]);
});

test('One frame per page, and only the last one is the commit', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 3, page 1, page 4], 4)', () => P.walAppend(wal, [{ page: 3, data: pageOf(30) }, { page: 1, data: pageOf(10) }, { page: 4, data: pageOf(40) }], 4));
  t.expect('file size: 32 + 3 × 4120', () => wal.file.size, 32 + 3 * 4120);
  t.expect('page and commit of frames 1, 2, 3', () => [1, 2, 3].map(k => frameHeader(wal.file, k).slice(0, 2)), [[3, 0], [1, 0], [4, 4]]);
  t.expect('salts of frame 3', () => frameHeader(wal.file, 3).slice(2, 4), [wal.salt1, wal.salt2]);
  t.expect('bytes 0, 2048 and 4095 of the data of each frame', () => [1, 2, 3].map(k => frameFill(wal.file, k)), [[30, 30, 30], [10, 10, 10], [40, 40, 40]]);
});

test('Each frame continues the checksum of the one before', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2, page 3], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(2) }, { page: 3, data: pageOf(3) }], 3));
  // Frame k sums its first 8 bytes and then its page, starting from the sum of frame k - 1.
  const expected = (k: number, previous: [number, number]): [number, number] => {
    const frame = wal.file.read(Wal.offset(k), FRAME_SIZE);
    return walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, previous, true), true);
  };
  const header: [number, number] = [u32(wal.file, 24), u32(wal.file, 28)];
  t.expect('file size: 32 + 2 × 4120', () => wal.file.size, 32 + 2 * 4120);
  t.expect('checksum of frame 1', () => frameHeader(wal.file, 1).slice(4), expected(1, header));
  t.expect('checksum of frame 2', () => frameHeader(wal.file, 2).slice(4), expected(2, expected(1, header)));
  t.expect('wal.checksum', () => wal.checksum, frameHeader(wal.file, 2).slice(4));
  // In a page that is all the same, both byte orders give the same checksum.
  const data = pageOf(4);
  data.set([1, 2, 3, 4]);
  t.do('walAppend(wal, [page 4], 4), with different bytes in one word', () => P.walAppend(wal, [{ page: 4, data }], 4));
  t.expect('checksum of frame 3, big-endian', () => frameHeader(wal.file, 3).slice(4), expected(3, expected(2, expected(1, header))));
});

test('One sync, after every write, and the Wal changes only after it', (t, P) => {
  const wal = new Wal();
  const seen: { writes: number; frames: number }[] = [];
  const sync = wal.file.sync.bind(wal.file);
  wal.file.sync = () => {
    seen.push({ writes: wal.file.writes, frames: wal.frames });
    sync();
  };
  t.do('walAppend(wal, [page 2, page 3, page 4], 4)', () => P.walAppend(wal, [2, 3, 4].map(page => ({ page, data: pageOf(page) })), 4));
  t.expect('syncs of the log', () => seen.length, 1);
  t.expect('writes before the sync, out of all writes', () => seen.length ? seen[0].writes : -1, wal.file.writes);
  t.expect('wal.frames at the moment of the sync', () => seen.length ? seen[0].frames : -1, 0);
  t.expect('wal.frames after walAppend', () => wal.frames, 3);
});

test('A second append goes after the last frame', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2, page 3], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(21) }, { page: 3, data: pageOf(31) }], 3));
  const header = wal.file.read(0, 32);
  t.do('walAppend(wal, [page 2, page 5], 5)', () => P.walAppend(wal, [{ page: 2, data: pageOf(22) }, { page: 5, data: pageOf(51) }], 5));
  t.expect('file size: 32 + 4 × 4120', () => wal.file.size, 32 + 4 * 4120);
  t.expect('the header did not change', () => [...wal.file.read(0, 32)], [...header]);
  t.expect('page and commit of frames 3 and 4', () => [3, 4].map(k => frameHeader(wal.file, k).slice(0, 2)), [[2, 0], [5, 5]]);
  const frame3 = wal.file.read(Wal.offset(3), FRAME_SIZE);
  const previous: [number, number] = [frameHeader(wal.file, 2)[4], frameHeader(wal.file, 2)[5]];
  t.expect('checksum of frame 3, continuing frame 2', () => frameHeader(wal.file, 3).slice(4),
    walChecksum(frame3, FRAME_HEADER, PAGE_SIZE, walChecksum(frame3, 0, 8, previous, true), true));
});

test('After the commit the Wal knows every frame of every page', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2, page 3], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(1) }, { page: 3, data: pageOf(1) }], 3));
  t.do('walAppend(wal, [page 2], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(2) }], 3));
  t.do('walAppend(wal, [page 4, page 2], 4)', () => P.walAppend(wal, [{ page: 4, data: pageOf(3) }, { page: 2, data: pageOf(3) }], 4));
  t.expect('wal.frames', () => wal.frames, 5);
  t.expect('wal.dbSize', () => wal.dbSize, 4);
  t.expect('wal.index', () => indexOf(wal), [[2, [1, 3, 5]], [3, [2]], [4, [4]]]);
  t.expect('wal.checksum', () => wal.checksum, frameHeader(wal.file, 5).slice(4));
});

// After a full checkpoint the log starts over: frames goes back to 0 and the salts change, but the
// file keeps the old bytes.
test('The log starts over with a new header, on top of the old one', (t, P) => {
  const wal = new Wal();
  t.do('two frames, and the log starts over with new salts', () => {
    P.walAppend(wal, [{ page: 2, data: pageOf(21) }, { page: 3, data: pageOf(31) }], 3);
    wal.frames = 0;
    wal.index = new Map();
    wal.checksum = [0, 0];
    wal.checkpointSeq = 1;
    wal.salt1 = 0x11223344;
    wal.salt2 = 0xa0b0c0d0;
  });
  t.do('walAppend(wal, [page 4], 4)', () => P.walAppend(wal, [{ page: 4, data: pageOf(41) }], 4));
  t.expect('the file neither shrank nor grew: 32 + 2 × 4120', () => wal.file.size, 32 + 2 * 4120);
  t.expect('checkpoint number and salts in the header', () => [12, 16, 20].map(i => u32(wal.file, i)), [1, 0x11223344, 0xa0b0c0d0]);
  t.expect('header checksum', () => [u32(wal.file, 24), u32(wal.file, 28)], walChecksum(wal.file.read(0, 24), 0, 24, [0, 0], true));
  t.expect('salts of frame 1', () => frameHeader(wal.file, 1).slice(2, 4), [0x11223344, 0xa0b0c0d0]);
  t.expect('what the reference walOpen reads: frames, dbSize and index', () => {
    const r = walOpen(WalFile.fromBytes(wal.file.bytes()));
    return [r.frames, r.dbSize, indexOf(r)];
  }, [1, 4, [[4, [1]]]]);
});

// A log of one frame with little-endian checksums, as sqlite3 leaves on a Mac, opened by the
// reference recovery.
function littleEndianLog(): Wal {
  const header = new Uint8Array(WAL_HEADER);
  [WAL_MAGIC_LE, WAL_VERSION, PAGE_SIZE, 0, 0x11223344, 0xa0b0c0d0].forEach((v, i) => putU32(header, i * 4, v));
  const start = walChecksum(header, 0, 24, [0, 0], false);
  start.forEach((v, i) => putU32(header, 24 + i * 4, v));
  const frame = new Uint8Array(FRAME_SIZE);
  [2, 2, 0x11223344, 0xa0b0c0d0].forEach((v, i) => putU32(frame, i * 4, v));
  frame.set(pageOf(21), FRAME_HEADER);
  walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, start, false), false).forEach((v, i) => putU32(frame, 16 + i * 4, v));
  const file = new WalFile();
  file.write(0, header);
  file.write(WAL_HEADER, frame);
  return walOpen(file);
}

test('An append to a little-endian log stays little-endian', (t, P) => {
  const wal = littleEndianLog();
  t.expect('wal.bigEndian and wal.frames of the open log', () => [wal.bigEndian, wal.frames], [false, 1]);
  // Different bytes in one word: in a page that is all the same, both orders give the same checksum.
  const data = pageOf(31);
  data.set([1, 2, 3, 4]);
  t.do('walAppend(wal, [page 3], 3)', () => P.walAppend(wal, [{ page: 3, data }], 3));
  const frame = wal.file.read(Wal.offset(2), FRAME_SIZE);
  const previous: [number, number] = [frameHeader(wal.file, 1)[4], frameHeader(wal.file, 1)[5]];
  t.expect('checksum of frame 2, little-endian', () => frameHeader(wal.file, 2).slice(4),
    walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, previous, false), false));
  t.expect('what the reference walOpen reads back', () => {
    const r = walOpen(WalFile.fromBytes(wal.file.bytes()));
    return [r.frames, r.dbSize];
  }, [2, 3]);
  t.do('the log starts over, and walAppend(wal, [page 2], 3)', () => {
    wal.frames = 0;
    wal.index = new Map();
    P.walAppend(wal, [{ page: 2, data: pageOf(22) }], 3);
  });
  t.expect('wal.bigEndian', () => wal.bigEndian, true);
  t.expect('what the reference walOpen reads back', () => {
    const r = walOpen(WalFile.fromBytes(wal.file.bytes()));
    return [r.bigEndian, r.frames, r.dbSize];
  }, [true, 1, 3]);
});

test('Nothing to write writes nothing', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 1], 1)', () => P.walAppend(wal, [{ page: 1, data: pageOf(1) }], 1));
  t.expect('file size, with one frame', () => wal.file.size, WAL_HEADER + FRAME_SIZE);
  const before = [wal.file.writes, wal.file.syncs];
  t.do('walAppend(wal, [], 1)', () => P.walAppend(wal, [], 1));
  t.expect('file size', () => wal.file.size, WAL_HEADER + FRAME_SIZE);
  t.expect('writes and syncs', () => [wal.file.writes, wal.file.syncs], before);
  t.expect('wal.frames', () => wal.frames, 1);
  const fresh = new Wal();
  t.do('walAppend(fresh, [], 1), on a log with no header yet', () => P.walAppend(fresh, [], 1));
  t.expect('file size, writes and syncs', () => [fresh.file.size, fresh.file.writes, fresh.file.syncs], [0, 0, 0]);
  t.do('walAppend(wal, [], 9)', () => P.walAppend(wal, [], 9));
  t.expect('wal.dbSize: still the one of the last commit', () => wal.dbSize, 1);
});

test('What walAppend writes, the reference walOpen reads back', (t, P) => {
  const wal = new Wal();
  t.do('three commits of 2, 1 and 3 pages', () => {
    P.walAppend(wal, [{ page: 1, data: pageOf(1) }, { page: 2, data: pageOf(2) }], 2);
    P.walAppend(wal, [{ page: 3, data: pageOf(3) }], 3);
    P.walAppend(wal, [{ page: 2, data: pageOf(4) }, { page: 4, data: pageOf(5) }, { page: 1, data: pageOf(6) }], 4);
  });
  const read = () => walOpen(WalFile.fromBytes(wal.file.bytes()));
  t.expect('frames, dbSize and salts, read back', () => {
    const r = read();
    return [r.frames, r.dbSize, r.salt1, r.salt2];
  }, [6, 4, wal.salt1, wal.salt2]);
  t.expect('index, read back', () => indexOf(read()), [[1, [1, 6]], [2, [2, 4]], [3, [3]], [4, [5]]]);
});
