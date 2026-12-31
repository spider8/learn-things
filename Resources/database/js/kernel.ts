/* What comes ready-made in the pocket database: the disk, UTF-8 text and the numbers in the file
   header. The learner's pieces (reference.ts) and the command layer (commands.ts) run on top of
   this. What Swift reads from the global object is declared with var. */

var PAGE_SIZE = 4096;

/* A column value: NULL, number (integer or real) or text. */
type Value = null | number | string;

/* ---------- UTF-8 ----------
   JavaScriptCore has no TextEncoder. */

function utf8Encode(text: string): Uint8Array {
  const out: number[] = [];
  for (const ch of text) {
    const c = ch.codePointAt(0)!;
    if (c < 0x80) out.push(c);
    else if (c < 0x800) out.push(0xc0 | (c >> 6), 0x80 | (c & 63));
    else if (c < 0x10000) out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63));
    else out.push(0xf0 | (c >> 18), 0x80 | ((c >> 12) & 63), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63));
  }
  return Uint8Array.from(out);
}

function utf8Decode(bytes: Uint8Array): string {
  let text = '';
  for (let i = 0; i < bytes.length; ) {
    const b = bytes[i];
    let c: number;
    let n: number;
    if (b < 0x80) { c = b; n = 1; }
    else if (b < 0xe0) { c = b & 31; n = 2; }
    else if (b < 0xf0) { c = b & 15; n = 3; }
    else { c = b & 7; n = 4; }
    for (let k = 1; k < n; k++) c = (c << 6) | (bytes[i + k] & 63);
    text += String.fromCodePoint(c);
    i += n;
  }
  return text;
}

/* ---------- Big-endian numbers ---------- */

function getU16(b: Uint8Array, at: number): number {
  return (b[at] << 8) | b[at + 1];
}

function putU16(b: Uint8Array, at: number, v: number): void {
  b[at] = (v >> 8) & 255;
  b[at + 1] = v & 255;
}

function getU32(b: Uint8Array, at: number): number {
  return ((b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3]) >>> 0;
}

function putU32(b: Uint8Array, at: number, v: number): void {
  b[at] = (v >>> 24) & 255;
  b[at + 1] = (v >>> 16) & 255;
  b[at + 2] = (v >>> 8) & 255;
  b[at + 3] = v & 255;
}

/* ---------- The record of what happened ----------
   The disk, the pager and the tree report here what they did. The pocket Database draws from this;
   in the tests nobody listens. */

interface TraceEvent {
  kind: string;
  page?: number;
  [field: string]: unknown;
}

/* The list is capped; the command's tallies (steps, splits, pages touched) are not. */
var __trace = { events: [] as TraceEvent[], on: false, total: 0, splits: 0, pages: new Set<number>() };

function startTrace(): void {
  __trace.events = [];
  __trace.total = 0;
  __trace.splits = 0;
  __trace.pages = new Set();
  __trace.on = true;
}

function trace(kind: string, fields: Record<string, unknown> = {}): void {
  if (!__trace.on) return;
  __trace.total++;
  if (kind === 'split') __trace.splits++;
  for (const n of [fields.page, fields.into].flat()) {
    if (Number.isInteger(n)) __trace.pages.add(n as number);
  }
  if (__trace.events.length < 600) __trace.events.push({ kind, ...fields });
}

/* ---------- The disk ----------
   A file of 4 KB pages, numbered from 1, kept in memory. Reading and writing copy the whole page,
   like a real disk, and each operation is counted. */

/* What Power failure needs to know about each file: the writes and syncs, in order, with the bytes
   of each write. It stays off outside it. */
interface FileOp {
  file: 'db' | 'wal';
  kind: 'write' | 'sync' | 'truncate';
  /* In a database write, the page; in a WAL one, where it starts in the file. */
  page?: number;
  offset?: number;
  data?: Uint8Array;
  size?: number;
}

var __ops: { list: FileOp[]; on: boolean } = { list: [], on: false };

function recordOp(op: FileOp): void {
  if (__ops.on) __ops.list.push(op);
}

class Disk {
  private pages: Uint8Array[] = [];
  reads = 0;
  writes = 0;
  syncs = 0;

  static fromBytes(bytes: Uint8Array): Disk {
    const disk = new Disk();
    for (let at = 0; at + PAGE_SIZE <= bytes.length; at += PAGE_SIZE) {
      disk.pages.push(bytes.slice(at, at + PAGE_SIZE));
    }
    return disk;
  }

  pageCount(): number {
    return this.pages.length;
  }

  read(n: number): Uint8Array {
    if (n < 1 || n > this.pages.length) {
      throw new RangeError(`Disk.read(${n}): the file has ${this.pages.length} pages`);
    }
    this.reads++;
    trace('read', { page: n });
    return this.pages[n - 1].slice();
  }

  write(n: number, data: Uint8Array): void {
    if (n < 1 || n > this.pages.length + 1) {
      throw new RangeError(`Disk.write(${n}): the file has ${this.pages.length} pages; it grows one page at a time`);
    }
    if (data.length !== PAGE_SIZE) throw new RangeError(`Disk.write(${n}): a page has ${PAGE_SIZE} bytes, not ${data.length}`);
    this.writes++;
    trace('write', { page: n });
    this.pages[n - 1] = data.slice();
    recordOp({ file: 'db', kind: 'write', page: n, data: this.pages[n - 1] });
  }

  /* Waits for the writes to actually reach the disk. Here it is just a mark: Power failure decides
     what gets lost between one sync and the next. */
  sync(): void {
    this.syncs++;
    trace('sync', { file: 'db' });
    recordOp({ file: 'db', kind: 'sync' });
  }

  /* The page as it is on disk, without counting as a read: this is how the lab screen looks at it. */
  peek(n: number): Uint8Array {
    return this.pages[n - 1];
  }

  /* The whole file, to write to the Mac or open with SQLite. */
  bytes(): Uint8Array {
    const out = new Uint8Array(this.pages.length * PAGE_SIZE);
    this.pages.forEach((p, i) => out.set(p, i * PAGE_SIZE));
    return out;
  }
}

/* ---------- The file header ----------
   The first 100 bytes of page 1. The fields the pocket database uses. */

var Header = {
  CHANGE_COUNTER: 24,
  PAGE_COUNT: 28,
  FIRST_FREELIST_TRUNK: 32,
  FREELIST_COUNT: 36,
  SCHEMA_COOKIE: 40,
  VERSION_VALID_FOR: 92,
  SIZE: 100,
};

/* A new page 1: the file header and, after it, the empty leaf of sqlite_schema. */
function newFirstPage(): Uint8Array {
  const b = new Uint8Array(PAGE_SIZE);
  b.set(utf8Encode('SQLite format 3\0'), 0);
  putU16(b, 16, PAGE_SIZE);
  b[18] = 1; // writing without WAL
  b[19] = 1; // reading without WAL
  b[20] = 0; // bytes reserved at the end of each page
  b[21] = 64; // maximum embedded payload fraction (fixed by the format)
  b[22] = 32; // minimum fraction
  b[23] = 32; // leaf fraction
  putU32(b, Header.PAGE_COUNT, 1);
  putU32(b, 44, 4); // schema format: 4 accepts types 8 and 9 (0 and 1 with no bytes)
  putU32(b, 56, 1); // UTF-8 text
  putU32(b, 96, 3054000); // the SQLite version the format imitates
  b[100] = 13; // sqlite_schema starts as an empty table leaf
  putU16(b, 105, PAGE_SIZE);
  return b;
}

/* ---------- The WAL file ----------
   SQLite's -wal: a 32-byte header and frames of 24 + 4096 bytes, one after another. It is a file of
   bytes, not pages: it grows by whatever each write asks for. */

var WAL_HEADER = 32;
var FRAME_HEADER = 24;
var FRAME_SIZE = FRAME_HEADER + PAGE_SIZE;
/* The magic tells the word order in the checksums: ...83 is big-endian, ...82 little-endian. */
var WAL_MAGIC_BE = 0x377f0683;
var WAL_MAGIC_LE = 0x377f0682;
var WAL_VERSION = 3007000;

class WalFile {
  private data = new Uint8Array(0);
  private length = 0;
  reads = 0;
  writes = 0;
  syncs = 0;

  static fromBytes(bytes: Uint8Array): WalFile {
    const file = new WalFile();
    file.data = bytes.slice();
    file.length = bytes.length;
    return file;
  }

  get size(): number {
    return this.length;
  }

  read(offset: number, length: number): Uint8Array {
    const out = new Uint8Array(length);
    if (offset < this.length) out.set(this.data.subarray(offset, Math.min(offset + length, this.length)));
    return out;
  }

  write(offset: number, bytes: Uint8Array): void {
    if (offset > this.length) throw new RangeError(`WalFile.write(${offset}): the file has ${this.length} bytes`);
    const end = offset + bytes.length;
    if (end > this.data.length) {
      const grown = new Uint8Array(Math.max(end, this.data.length * 2, 4 * FRAME_SIZE));
      grown.set(this.data.subarray(0, this.length));
      this.data = grown;
    }
    this.data.set(bytes, offset);
    this.length = Math.max(this.length, end);
    this.writes++;
    // A frame starts with the number of the page it holds.
    const frame = offset >= WAL_HEADER && (offset - WAL_HEADER) % FRAME_SIZE === 0 && bytes.length >= 4;
    trace('wal-write', { offset, size: bytes.length, ...(frame ? { page: getU32(bytes, 0) } : {}) });
    recordOp({ file: 'wal', kind: 'write', offset, data: bytes.slice() });
  }

  sync(): void {
    this.syncs++;
    trace('sync', { file: 'wal' });
    recordOp({ file: 'wal', kind: 'sync' });
  }

  truncate(size: number): void {
    this.length = Math.min(size, this.length);
    recordOp({ file: 'wal', kind: 'truncate', size });
  }

  bytes(): Uint8Array {
    return this.data.slice(0, this.length);
  }
}

/* The salt of a new WAL comes from here, not from the clock: the same command always yields the same file. */
var __salt = { seed: 0x5eed1e55 };

function nextSalt(): number {
  __salt.seed = (Math.imul(__salt.seed, 1103515245) + 12345) >>> 0;
  return __salt.seed;
}

/* Thrown when another connection is already writing, or when the snapshot of whoever wants to write
   is stale. The message is SQLITE_BUSY's. */
class BusyError extends Error {
  constructor(message = 'database is locked') {
    super(message);
    this.name = 'BusyError';
  }
}

/* A reader: the last WAL frame it sees. 0 means only the database file. */
interface Snapshot {
  mark: number;
}

/* The WAL state that the part 4 pieces read and change. In SQLite much of this lives in the -shm,
   the WAL index shared between processes; here it stays in memory. */
class Wal {
  readonly file: WalFile;
  /* From the header: the checkpoint number and the two salts, which every valid frame repeats. */
  checkpointSeq = 0;
  salt1 = 0;
  salt2 = 0;
  /* Whether the checksums are big-endian, like the ones this database writes. */
  bigEndian = true;
  /* The last frame of the last complete commit: SQLite's mxFrame. */
  frames = 0;
  /* The checksum after frame `frames` (or after the header, with no frames). */
  checksum: [number, number] = [0, 0];
  /* For each page, the frames that hold it, in ascending order. Only frames of complete commits. */
  index = new Map<number, number[]>();
  /* How many pages the database has after the last commit. */
  dbSize = 0;
  /* Up to which frame the content has been copied back to the database file. */
  backfilled = 0;
  /* The open readers and the writer, if there is one. */
  readers: Snapshot[] = [];
  writer: Snapshot | null = null;

  constructor(file: WalFile = new WalFile()) {
    this.file = file;
    this.salt1 = nextSalt();
    this.salt2 = nextSalt();
  }

  /* Where frame k (counting from 1) starts in the file. */
  static offset(k: number): number {
    return WAL_HEADER + (k - 1) * FRAME_SIZE;
  }

  /* The 4096 bytes of the page held in frame k. Counts as a read. */
  frameData(k: number): Uint8Array {
    this.file.reads++;
    trace('wal-read', { frame: k, page: getU32(this.file.read(Wal.offset(k), 4), 0) });
    return this.file.read(Wal.offset(k) + FRAME_HEADER, PAGE_SIZE);
  }

  /* The database size recorded in commit frame k. */
  commitSize(k: number): number {
    return getU32(this.file.read(Wal.offset(k) + 4, 4), 0);
  }
}

/* ---------- Statistics ----------
   What an ANALYZE would leave at hand for the planner. Only the range challenge fills them in:
   without them both functions return null, and the planner follows the rules of checkpoint 12. */
interface TableStats {
  /* How many pages the table has. */
  pages: number;
  /* The name of the index with a histogram, how many entries it has, and the bounds of groups with
     the same number of rows, from the lowest value to the highest. */
  index: string;
  rows: number;
  bounds: number[];
}

var __stats: Record<string, TableStats> = {};

/* How many pages a scan of this table reads, or null without statistics. */
function tablePages(table: { name: string }): number | null {
  return __stats[table.name]?.pages ?? null;
}

/* How many index rows should fall between the two bounds (null: no bound), or null without
   statistics. Within a histogram group, it assumes the values are evenly spread. */
function estimateRows(index: { name: string }, low: { value: Value } | null, high: { value: Value } | null): number | null {
  const stats = Object.values(__stats).find(s => s.index === index.name);
  if (!stats) return null;
  const groups = stats.bounds.length - 1;
  const before = (value: Value): number => {
    if (typeof value !== 'number') return value === null ? 0 : 1;
    for (let i = 0; i < groups; i++) {
      const [from, to] = [stats.bounds[i], stats.bounds[i + 1]];
      if (value <= from) return i / groups;
      if (value < to) return (i + (value - from) / (to - from)) / groups;
    }
    return 1;
  };
  const share = (high ? before(high.value) : 1) - (low ? before(low.value) : 0);
  return Math.round(stats.rows * Math.max(share, 0));
}
