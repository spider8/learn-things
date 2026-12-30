// Recovery tests. Each log is written by the reference walAppend, then damaged by hand the way a
// crash damages it, and opened again from its bytes alone.

function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

// A log with one commit per list: commits([[2, 3], [2]]) writes pages 2 and 3, then page 2 again.
function commits(lists: number[][]): Wal {
  const wal = new Wal();
  let fill = 1;
  for (const pages of lists) walAppend(wal, pages.map(page => ({ page, data: pageOf(fill++) })), Math.max(...pages));
  return wal;
}

function copy(wal: Wal): WalFile {
  return WalFile.fromBytes(wal.file.bytes());
}

function indexOf(wal: Wal): [number, number[]][] {
  return [...wal.index.entries()].sort((a, b) => a[0] - b[0]).map(([p, f]) => [p, [...f]]);
}

function summary(wal: Wal) {
  return { frames: wal.frames, dbSize: wal.dbSize, index: indexOf(wal) };
}

const nothing = { frames: 0, dbSize: 0, index: [] };

test('An empty or short file is an empty log', (t, P) => {
  t.expect('walOpen of a log of one frame', () => P.walOpen(copy(commits([[1]]))).frames, 1);
  t.expect('walOpen of an empty file', () => summary(P.walOpen(new WalFile())), nothing);
  const header = copy(commits([[1]])).read(0, 20);
  t.expect('walOpen of 20 bytes of a header', () => summary(P.walOpen(WalFile.fromBytes(header))), nothing);
});

test('walOpen finds every committed frame', (t, P) => {
  const written = commits([[1, 2], [3], [2, 4, 1]]);
  let wal: Wal | null = null;
  t.do('wal = walOpen(file)', () => { wal = P.walOpen(copy(written)); });
  t.expect('frames, dbSize and index', () => summary(wal!), { frames: 6, dbSize: 4, index: [[1, [1, 6]], [2, [2, 4]], [3, [3]], [4, [5]]] });
  t.expect('salts and checkpoint number', () => [wal!.salt1, wal!.salt2, wal!.checkpointSeq], [written.salt1, written.salt2, written.checkpointSeq]);
  t.expect('wal.checksum', () => wal!.checksum, written.checksum);
  t.expect('wal.bigEndian', () => wal!.bigEndian, true);
  t.expect('the file is the one given', () => wal!.file.size, written.file.size);
  // In a page that is all the same, both byte orders give the same checksum.
  const data = pageOf(7);
  data.set([1, 2, 3, 4]);
  t.do('commit page 5, with different bytes in one word', () => walAppend(written, [{ page: 5, data }], 5));
  t.expect('frames, opened again', () => P.walOpen(copy(written)).frames, 7);
});

test('A transaction with no commit frame is left out', (t, P) => {
  const written = commits([[1, 2], [3, 4, 5]]);
  const file = copy(written);
  t.do('cut the file before the last frame, the commit of [3, 4, 5]', () => file.truncate(Wal.offset(5)));
  t.expect('walOpen after the cut', () => summary(P.walOpen(file)), { frames: 2, dbSize: 2, index: [[1, [1]], [2, [2]]] });
  t.expect('wal.checksum: the one in frame 2', () => P.walOpen(file).checksum,
    [getU32(file.read(Wal.offset(2) + 16, 4), 0), getU32(file.read(Wal.offset(2) + 20, 4), 0)]);
});

test('A frame cut in half ends the log', (t, P) => {
  const file = copy(commits([[1], [2], [3]]));
  t.do('cut the file in the middle of frame 3', () => file.truncate(Wal.offset(3) + 2000));
  t.expect('walOpen after the cut', () => summary(P.walOpen(file)), { frames: 2, dbSize: 2, index: [[1, [1]], [2, [2]]] });
  const torn = copy(commits([[1], [2], [3]]));
  t.do('zero the second half of the page in frame 3', () => torn.write(Wal.offset(3) + FRAME_HEADER + 2048, new Uint8Array(2048)));
  t.expect('walOpen of the torn frame', () => summary(P.walOpen(torn)), { frames: 2, dbSize: 2, index: [[1, [1]], [2, [2]]] });
});

test('A bad frame ends the log, even with good ones after it', (t, P) => {
  const file = copy(commits([[1], [2], [3], [4]]));
  t.do('change one byte of the page in frame 2', () => file.write(Wal.offset(2) + FRAME_HEADER + 100, new Uint8Array([0xee])));
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});

test('Frames swapped in place fail the running sum', (t, P) => {
  const file = copy(commits([[1], [2], [3]]));
  const two = file.read(Wal.offset(2), FRAME_SIZE);
  const three = file.read(Wal.offset(3), FRAME_SIZE);
  t.do('swap frames 2 and 3, each whole', () => {
    file.write(Wal.offset(2), three);
    file.write(Wal.offset(3), two);
  });
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});

test('Frames with old salts belong to an older log', (t, P) => {
  const wal = commits([[1], [2], [3]]);
  t.do('start the log over, as a checkpoint does, and commit page 5', () => {
    wal.frames = 0;
    wal.index = new Map();
    wal.checksum = [0, 0];
    wal.checkpointSeq++;
    wal.salt1++;
    wal.salt2 = nextSalt();
    walAppend(wal, [{ page: 5, data: pageOf(50) }], 5);
  });
  t.expect('file size: still 3 frames', () => wal.file.size, 32 + 3 * 4120);
  const opened = () => P.walOpen(copy(wal));
  t.expect('walOpen', () => summary(opened()), { frames: 1, dbSize: 5, index: [[5, [1]]] });
  t.expect('checkpoint number and salts', () => [opened().checkpointSeq, opened().salt1, opened().salt2], [wal.checkpointSeq, wal.salt1, wal.salt2]);
});

test('A frame with other salts fails even with a right checksum', (t, P) => {
  const wal = commits([[1], [2]]);
  const file = copy(wal);
  t.do('rewrite frame 2 with salt 1 plus one, and a checksum that follows frame 1', () => {
    const frame = file.read(Wal.offset(2), FRAME_SIZE);
    putU32(frame, 8, (wal.salt1 + 1) >>> 0);
    const previous: [number, number] = [getU32(file.read(Wal.offset(1) + 16, 4), 0), getU32(file.read(Wal.offset(1) + 20, 4), 0)];
    const sum = walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, previous, true), true);
    putU32(frame, 16, sum[0]);
    putU32(frame, 20, sum[1]);
    file.write(Wal.offset(2), frame);
  });
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});

test('A header that is not a WAL header means an empty log', (t, P) => {
  const written = new Wal();
  written.checkpointSeq = 9;
  walAppend(written, [{ page: 1, data: pageOf(1) }], 1);
  walAppend(written, [{ page: 2, data: pageOf(2) }], 2);
  // What walOpen found: a rejected header leaves the Wal as new, with checkpoint number 0.
  const rejected = (wal: Wal) => ({ frames: wal.frames, checkpointSeq: wal.checkpointSeq });
  // One word of the header changed; its checksum written again, unless the word is the checksum.
  const broken = (offset: number, value: number) => {
    const file = copy(written);
    const header = file.read(0, WAL_HEADER);
    putU32(header, offset, value);
    if (offset < 24) {
      const sum = walChecksum(header, 0, 24, [0, 0], true);
      putU32(header, 24, sum[0]);
      putU32(header, 28, sum[1]);
    }
    file.write(0, header);
    return file;
  };
  t.expect('walOpen of the log as written: frames', () => P.walOpen(copy(written)).frames, 2);
  t.expect('walOpen with magic 0x377f0684', () => rejected(P.walOpen(broken(0, 0x377f0684))), { frames: 0, checkpointSeq: 0 });
  t.expect('walOpen with version 3007001', () => rejected(P.walOpen(broken(4, 3007001))), { frames: 0, checkpointSeq: 0 });
  t.expect('walOpen with page size 1024', () => rejected(P.walOpen(broken(8, 1024))), { frames: 0, checkpointSeq: 0 });
  t.expect('walOpen with a wrong header checksum', () => rejected(P.walOpen(broken(24, 12345))), { frames: 0, checkpointSeq: 0 });
  // Salt 2 is the last word: changing it alone changes only the second half of the checksum.
  const salted = () => {
    const file = copy(written);
    file.write(20, new Uint8Array([file.read(20, 1)[0] ^ 1]));
    return file;
  };
  t.expect('walOpen with one bit of salt 2 changed', () => rejected(P.walOpen(salted())), { frames: 0, checkpointSeq: 0 });
  const alone = P.walOpen(WalFile.fromBytes(written.file.read(0, WAL_HEADER)));
  t.expect('walOpen of the header alone: frames, salts and wal.checksum', () => [alone.frames, alone.salt1, alone.salt2, alone.checksum],
    [0, written.salt1, written.salt2, [getU32(written.file.read(24, 4), 0), getU32(written.file.read(28, 4), 0)]]);
});

// A log in little-endian, as sqlite3 writes it on a Mac: magic 0x377f0682 and checksums that read
// each word with its bytes the other way round. The numbers themselves stay big-endian.
function littleEndian(lists: number[][]): WalFile {
  const file = new WalFile();
  const header = new Uint8Array(WAL_HEADER);
  [WAL_MAGIC_LE, WAL_VERSION, PAGE_SIZE, 7, 0x0a0b0c0d, 0x01020304].forEach((v, i) => putU32(header, i * 4, v));
  let sum = walChecksum(header, 0, 24, [0, 0], false);
  putU32(header, 24, sum[0]);
  putU32(header, 28, sum[1]);
  file.write(0, header);
  let k = 0;
  let fill = 1;
  for (const pages of lists) {
    pages.forEach((page, i) => {
      const frame = new Uint8Array(FRAME_SIZE);
      putU32(frame, 0, page);
      putU32(frame, 4, i === pages.length - 1 ? 9 : 0);
      putU32(frame, 8, 0x0a0b0c0d);
      putU32(frame, 12, 0x01020304);
      frame.set(pageOf(fill++), FRAME_HEADER);
      sum = walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, sum, false), false);
      putU32(frame, 16, sum[0]);
      putU32(frame, 20, sum[1]);
      file.write(Wal.offset(++k), frame);
    });
  }
  return file;
}

test('A little-endian log, like the ones sqlite3 writes on a Mac', (t, P) => {
  let wal: Wal | null = null;
  t.do('wal = walOpen(file)', () => { wal = P.walOpen(littleEndian([[1, 2], [2]])); });
  t.expect('frames, dbSize and index', () => summary(wal!), { frames: 3, dbSize: 9, index: [[1, [1]], [2, [2, 3]]] });
  t.expect('wal.bigEndian', () => wal!.bigEndian, false);
  t.expect('checkpoint number and salts', () => [wal!.checkpointSeq, wal!.salt1, wal!.salt2], [7, 0x0a0b0c0d, 0x01020304]);
});

test('walFind gives the newest frame up to a limit', (t, P) => {
  const wal = commits([[2], [3], [2], [4], [2]]);
  t.expect('walFind(wal, 2, 5)', () => P.walFind(wal, 2, 5), 5);
  t.expect('walFind(wal, 2, 4)', () => P.walFind(wal, 2, 4), 3);
  t.expect('walFind(wal, 2, 2)', () => P.walFind(wal, 2, 2), 1);
  t.expect('walFind(wal, 2, 0)', () => P.walFind(wal, 2, 0), 0);
  t.expect('walFind(wal, 4, 3)', () => P.walFind(wal, 4, 3), 0);
  t.expect('walFind(wal, 9, 5)', () => P.walFind(wal, 9, 5), 0);
});

// Frame `k` of a log changed by `edit`, with a checksum that follows the frame before it.
function forged(wal: Wal, k: number, edit: (frame: Uint8Array) => void): WalFile {
  const file = copy(wal);
  const frame = file.read(Wal.offset(k), FRAME_SIZE);
  edit(frame);
  const before = file.read(Wal.offset(k - 1), FRAME_HEADER);
  const sum = walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, [getU32(before, 16), getU32(before, 20)], true), true);
  putU32(frame, 16, sum[0]);
  putU32(frame, 20, sum[1]);
  file.write(Wal.offset(k), frame);
  return file;
}

test('Every part of the check on a frame counts', (t, P) => {
  const wal = commits([[1], [2], [3]]);
  const one = { frames: 1, dbSize: 1, index: [[1, [1]]] };
  t.expect('walOpen with another salt 2 in frame 2, and a right checksum',
    () => summary(P.walOpen(forged(wal, 2, frame => putU32(frame, 12, (wal.salt2 + 1) >>> 0)))), one);
  t.expect('walOpen with page number 0 in frame 2, and a right checksum',
    () => summary(P.walOpen(forged(wal, 2, frame => putU32(frame, 0, 0)))), one);
  // Only the stored word changes, so frame 3 still continues the sum of the bytes before it.
  for (const [at, word] of [[16, 'first'], [20, 'second']] as [number, string][]) {
    const file = copy(wal);
    file.write(Wal.offset(2) + at, new Uint8Array([file.read(Wal.offset(2) + at, 1)[0] ^ 1]));
    t.expect(`walOpen with the ${word} checksum word of frame 2 changed`, () => summary(P.walOpen(file)), one);
  }
});

test('A frame that lost only zeros is still cut', (t, P) => {
  const wal = commits([[1]]);
  t.do('commit page 2, which is all zeros', () => walAppend(wal, [{ page: 2, data: pageOf(0) }], 2));
  const file = copy(wal);
  t.do('cut the last 100 bytes of the file', () => file.truncate(file.size - 100));
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});
