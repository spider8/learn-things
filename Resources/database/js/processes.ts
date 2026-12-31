/* The database as one process among others: the same file, the same -wal and the same -shm that
   /usr/bin/sqlite3 opens at the same time, coordinated as SQLite coordinates them. Not a learner
   piece: it calls the pieces by name (the part 4 WAL and the checkpoint 19 index), and in the Two
   processes lab they can be the learner's.

   What Swift hands over, in __host: the database file and the -wal as HostFile, the -shm mapped in
   memory with the POSIX byte locks, and whether this process was the first to open it. The SHARED
   lock on the database file and the -shm lock that says "someone is here" stay with Swift. */

interface HostFile {
  size(): number;
  read(offset: number, length: number): Uint8Array;
  write(offset: number, bytes: Uint8Array): void;
  sync(): void;
  truncate(size: number): void;
}

/* The real -wal looking like WalFile, so that walAppend and walOpen cannot tell the difference. */
class HostWalFile {
  reads = 0;
  writes = 0;
  syncs = 0;

  constructor(readonly host: HostFile) {}

  get size(): number {
    return this.host.size();
  }

  read(offset: number, length: number): Uint8Array {
    const out = new Uint8Array(length);
    const size = this.host.size();
    if (offset < size) out.set(this.host.read(offset, Math.min(length, size - offset)));
    return out;
  }

  write(offset: number, bytes: Uint8Array): void {
    this.writes++;
    this.host.write(offset, bytes);
  }

  sync(): void {
    this.syncs++;
    this.host.sync();
  }

  truncate(size: number): void {
    this.host.truncate(size);
  }

  bytes(): Uint8Array {
    return this.host.read(0, this.host.size());
  }
}

/* A process attached to the shared log. To the pager it looks like a Disk: it reads each page
   through the snapshot of the open read transaction, and what the pager writes is held until the
   commit. */
class SharedWal {
  /* The index header as it was when the last read transaction began. */
  header: WalIndexHeader | null = null;
  /* The read mark whose lock this process holds, or -1 outside a transaction. */
  slot = -1;
  /* The first frame not yet copied to the database file when the read began. */
  minFrame = 1;
  writing = false;
  readonly pending = new Map<number, Uint8Array>();
  readonly wal: HostWalFile;

  constructor(readonly db: HostFile, wal: HostFile, readonly shm: Shm) {
    this.wal = new HostWalFile(wal);
  }

  /* ---------- The Disk interface ---------- */

  pageCount(): number {
    const h = this.header!;
    return h.frames > 0 ? h.pages : Math.floor(this.db.size() / PAGE_SIZE);
  }

  read(n: number): Uint8Array {
    const frame = shmFind(this.shm, n, this.minFrame, this.header!.frames);
    if (frame > 0) return this.wal.read(Wal.offset(frame) + FRAME_HEADER, PAGE_SIZE);
    const out = new Uint8Array(PAGE_SIZE);
    const at = (n - 1) * PAGE_SIZE;
    if (at < this.db.size()) out.set(this.db.read(at, Math.min(PAGE_SIZE, this.db.size() - at)));
    return out;
  }

  peek(n: number): Uint8Array {
    return this.read(n);
  }

  write(n: number, data: Uint8Array): void {
    this.pending.set(n, data.slice());
  }

  sync(): void {}

  /* ---------- The header and the order of writes ----------
     Whoever sees the new header must also see the frames it announces in the index. Without the
     barrier, an ARM core can show another the header before the entries, and the reader would read
     from the database file a page that has already changed. SQLite puts its own between the two
     copies (walShmBarrier); here the copies belong to the learner's piece, so it goes around them.
     Between the copies it is not needed: a half-written header has differing copies or the wrong
     checksum. */

  private readHeader(): WalIndexHeader | null {
    const h = shmReadHeader(this.shm);
    this.shm.barrier();
    return h;
  }

  private publish(header: WalIndexHeader): void {
    this.shm.barrier();
    shmWriteHeader(this.shm, header);
  }

  /* ---------- Reading ---------- */

  /* Opens a read transaction and says whether the database changed since the previous one: if so,
     the pager's cache is stale. Nothing here waits: a race lost to another process is retried, and
     after many tries the process gives up with "database is locked". */
  beginRead(): boolean {
    for (let tries = 0; tries < 100; tries++) {
      const h = this.readHeader();
      if (!h) {
        this.recover();
        continue;
      }
      const slot = shmBeginRead(this.shm, h.frames);
      if (slot < 0) continue;
      // After the lock, the header still has to be the same: otherwise the mark may not protect
      // what this reader is going to read.
      this.shm.barrier();
      const again = this.readHeader();
      if (!again || !sameHeader(again, h)) {
        this.shm.locks.unlock(WAL_READ_LOCK(slot));
        continue;
      }
      const changed = !this.header || !sameHeader(this.header, h);
      this.header = h;
      this.slot = slot;
      this.minFrame = shmInfo(this.shm).backfill + 1;
      return changed;
    }
    throw new BusyError();
  }

  endRead(): void {
    if (this.slot >= 0) this.shm.locks.unlock(WAL_READ_LOCK(this.slot));
    this.slot = -1;
  }

  /* ---------- Writing ---------- */

  /* One writer at a time, and only from the newest log: if another process committed after this
     read began, writing would overwrite what it did not see (SQLITE_BUSY_SNAPSHOT). */
  beginWrite(): void {
    if (!this.shm.locks.exclusive(WAL_WRITE_LOCK)) throw new BusyError();
    const now = this.readHeader();
    if (!now || !sameHeader(now, this.header!)) {
      this.shm.locks.unlock(WAL_WRITE_LOCK);
      throw new BusyError();
    }
    this.writing = true;
  }

  endWrite(): void {
    if (this.writing) this.shm.locks.unlock(WAL_WRITE_LOCK);
    this.writing = false;
  }

  /* The transaction's frames at the end of the -wal, the page numbers in the index, and the new
     header last: only then do the other processes start to see it. */
  commit(nPage: number): void {
    const pages = [...this.pending.entries()].sort((a, b) => a[0] - b[0]).map(([page, data]) => ({ page, data }));
    this.pending.clear();
    if (pages.length === 0) return;
    this.restartIfDone();
    const h = this.header!;
    this.forgetPast(h.frames);
    const wal = new Wal(this.wal as unknown as WalFile);
    wal.frames = h.frames;
    wal.checksum = [h.checksum[0], h.checksum[1]];
    wal.bigEndian = h.bigEndian;
    wal.dbSize = h.pages;
    wal.salt1 = h.salt1;
    wal.salt2 = h.salt2;
    wal.checkpointSeq = getU32(this.wal.read(0, WAL_HEADER), 12);
    if (h.frames === 0) {
      // The log restarts: new salts make every old frame still in the file invalid.
      wal.salt1 = (h.salt1 + 1) >>> 0;
      wal.salt2 = nextSalt();
      wal.checkpointSeq = (wal.checkpointSeq + 1) >>> 0;
    }
    walAppend(wal, pages, nPage);
    pages.forEach((p, i) => shmAppend(this.shm, h.frames + 1 + i, p.page));
    const next: WalIndexHeader = {
      change: (h.change + 1) >>> 0, bigEndian: wal.bigEndian, frames: wal.frames, pages: nPage,
      checksum: [wal.checksum[0], wal.checksum[1]], salt1: wal.salt1, salt2: wal.salt2,
    };
    this.publish(next);
    this.header = next;
  }

  /* If the read began with everything already copied to the database (mark 0) and nobody is reading
     the log, the first commit restarts the -wal at frame 1, like SQLite's walRestartLog. It needs
     marks 1 to 4 to itself: a reader on one of them may still read the old frames. */
  private restartIfDone(): void {
    const info = shmInfo(this.shm);
    if (this.slot !== 0 || info.backfill === 0) return;
    const taken: number[] = [];
    for (let i = 1; i < SHM_READERS; i++) {
      if (!this.shm.locks.exclusive(WAL_READ_LOCK(i))) break;
      taken.push(i);
    }
    if (taken.length === SHM_READERS - 1) {
      const h = this.header!;
      const restarted: WalIndexHeader = { ...h, checksum: [h.checksum[0], h.checksum[1]], frames: 0 };
      this.publish(restarted);
      const b = this.shm.block(0);
      putU32LE(b, ShmInfo.BACKFILL, 0);
      putU32LE(b, ShmInfo.BACKFILL_ATTEMPTED, 0);
      putU32LE(b, ShmInfo.READ_MARK + 4, 0);
      for (let i = 2; i < SHM_READERS; i++) putU32LE(b, ShmInfo.READ_MARK + 4 * i, SHM_NOT_USED);
      this.header = restarted;
      this.minFrame = 1;
    }
    for (const i of taken) this.shm.locks.unlock(WAL_READ_LOCK(i));
  }

  /* A process that died in the middle of a transaction may have left frames after the last commit
     in the index. They are removed before the next writer uses the same positions. */
  private forgetPast(frames: number): void {
    const block = shmBlockOf(frames + 1);
    const zero = shmZero(block);
    const bytes = this.shm.block(block);
    const list = block === 0 ? SHM_HEADER : 0;
    const keep = frames - zero;
    if (keep <= 0) return;
    for (let slot = 0; slot < SHM_SLOTS; slot++) {
      if (getU16LE(bytes, SHM_HASH + 2 * slot) > keep) putU16LE(bytes, SHM_HASH + 2 * slot, 0);
    }
    bytes.fill(0, list + 4 * keep, SHM_HASH);
  }

  /* ---------- Checkpoint ---------- */

  /* Copies to the database file what no reader still needs to read from the log, like PASSIVE mode:
     it waits for nobody. Returns the three columns of PRAGMA wal_checkpoint. */
  checkpoint(): [number, number, number] {
    const locks = this.shm.locks;
    if (!locks.exclusive(WAL_CKPT_LOCK)) return [1, -1, -1];
    try {
      const h = this.readHeader();
      if (!h) return [1, -1, -1];
      const b = this.shm.block(0);
      // The limit is the oldest reader: a mark smaller than the log, with its lock held by someone,
      // stops the checkpoint there. A mark with nobody on it moves up to the end of the log.
      let safe = h.frames;
      for (let i = 1; i < SHM_READERS; i++) {
        const mark = getU32LE(b, ShmInfo.READ_MARK + 4 * i);
        if (safe > mark) {
          if (locks.exclusive(WAL_READ_LOCK(i))) {
            putU32LE(b, ShmInfo.READ_MARK + 4 * i, i === 1 ? safe : SHM_NOT_USED);
            locks.unlock(WAL_READ_LOCK(i));
          } else {
            safe = mark;
          }
        }
      }
      const backfill = getU32LE(b, ShmInfo.BACKFILL);
      // Whoever reads with mark 0 reads the database file directly: while they read, nothing is
      // written there.
      if (backfill < safe && locks.exclusive(WAL_READ_LOCK(0))) {
        putU32LE(b, ShmInfo.BACKFILL_ATTEMPTED, safe);
        const pages = new Set<number>();
        for (let k = backfill + 1; k <= safe; k++) pages.add(shmPageOf(this.shm, k));
        for (const page of [...pages].sort((x, y) => x - y)) {
          const frame = shmFind(this.shm, page, backfill + 1, safe);
          this.db.write((page - 1) * PAGE_SIZE, this.wal.read(Wal.offset(frame) + FRAME_HEADER, PAGE_SIZE));
        }
        if (safe === h.frames && this.db.size() > h.pages * PAGE_SIZE) this.db.truncate(h.pages * PAGE_SIZE);
        this.db.sync();
        putU32LE(b, ShmInfo.BACKFILL, safe);
        locks.unlock(WAL_READ_LOCK(0));
      }
      return [0, h.frames, getU32LE(b, ShmInfo.BACKFILL)];
    } finally {
      locks.unlock(WAL_CKPT_LOCK);
    }
  }

  /* ---------- Recovery ---------- */

  /* The index has no valid header: this process is the first to open the -shm, or someone died
     while writing the header. The index is rebuilt from the -wal, with the recovery piece, holding
     the writer, checkpoint and recovery locks, so that nobody touches the log meanwhile. */
  private recover(): void {
    const locks = this.shm.locks;
    if (!locks.exclusive(WAL_WRITE_LOCK)) throw new BusyError();
    const taken = [WAL_WRITE_LOCK];
    try {
      if (this.readHeader()) return;
      for (const lock of [WAL_CKPT_LOCK, WAL_RECOVER_LOCK]) {
        if (!locks.exclusive(lock)) throw new BusyError();
        taken.push(lock);
      }
      const wal = walOpen(this.wal as unknown as WalFile);
      for (let k = 1; k <= wal.frames; k++) shmAppend(this.shm, k, getU32(this.wal.read(Wal.offset(k), 4), 0));
      const b = this.shm.block(0);
      putU32LE(b, ShmInfo.BACKFILL, 0);
      putU32LE(b, ShmInfo.BACKFILL_ATTEMPTED, wal.frames);
      putU32LE(b, ShmInfo.READ_MARK, 0);
      for (let i = 1; i < SHM_READERS; i++) {
        if (!locks.exclusive(WAL_READ_LOCK(i))) continue;
        putU32LE(b, ShmInfo.READ_MARK + 4 * i, i === 1 && wal.frames > 0 ? wal.frames : SHM_NOT_USED);
        locks.unlock(WAL_READ_LOCK(i));
      }
      this.publish({
        change: 0, bigEndian: wal.bigEndian, frames: wal.frames, pages: wal.frames > 0 ? wal.dbSize : 0,
        checksum: [wal.checksum[0], wal.checksum[1]], salt1: wal.salt1, salt2: wal.salt2,
      });
    } finally {
      for (const lock of taken.reverse()) locks.unlock(lock);
    }
  }

  /* Releases everything: the locks belong to the process, and the system also releases them when it dies. */
  close(): void {
    this.pending.clear();
    this.endWrite();
    this.endRead();
  }
}

/* The usual command layer, with a single connection, on top of the shared log. Transactions become
   SharedWal's; the rest (the SQL, the catalog, the trees) is the same Database. */
class ProcessDatabase extends Database {
  log!: SharedWal;

  constructor(log: SharedWal, capacity: number) {
    log.beginRead();
    log.endRead();
    super(log as unknown as Disk, capacity);
    // Database would open its own log in memory on seeing header bytes 18 and 19. Here the log
    // lives underneath, in the files, and the pager only sees pages.
    this.wal = null;
    this.log = log;
  }

  protected begin(c: Connection): void {
    if (this.log.beginRead()) c.pager = new Pager(this.log as unknown as Disk, this.capacity);
  }

  protected writeLock(c: Connection): void {
    if (c.writing) return;
    this.log.beginWrite();
    c.writing = true;
  }

  protected commit(c: Connection): void {
    c.explicit = false;
    if (c.writing) {
      c.pager.flush();
      this.log.commit(c.pager.pageCount);
      this.log.endWrite();
      c.writing = false;
    }
    this.log.endRead();
  }

  protected rollback(c: Connection): void {
    c.explicit = false;
    this.log.pending.clear();
    this.log.endWrite();
    this.log.endRead();
    c.writing = false;
    c.pager = new Pager(this.log as unknown as Disk, this.capacity);
  }

  protected pragma(c: Connection, name: string, value: string | null): Result {
    switch (name) {
      case 'journal_mode':
        if (value === null || value === 'wal') return { columns: ['journal_mode'], rows: [['wal']] };
        throw new SQLError(tr('other processes share this database through the log: it stays in WAL mode',
          'outros processos dividem este banco pelo log: ele fica no modo WAL'));
      case 'wal_checkpoint':
        return { columns: ['busy', 'log', 'checkpointed'], rows: [this.log.checkpoint()] };
      default:
        throw new SQLError(tr(`unknown pragma: ${name}`, `pragma desconhecido: ${name}`));
    }
  }
}

/* The Two processes lab: this database is one of the processes; the other is sqlite3, which Swift
   runs. Everything comes back as JSON. */
var __proc = (() => {
  const ref = { walChecksum, shmReadHeader };
  let log: SharedWal | null = null;
  let db: ProcessDatabase | null = null;

  function open(capacity: number): void {
    const host = (globalThis as any).__host;
    __salt.seed = 0x5eed1e55;
    log = new SharedWal(host.db, host.wal, host.shm);
    db = new ProcessDatabase(log, capacity);
  }

  function close(): void {
    log?.close();
    log = null;
    db = null;
  }

  /* The rows as sqlite3 prints them in list mode: columns separated by |, NULL empty. */
  function exec(sql: string, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    try {
      const r = db!.exec(sql, 'A');
      const lines = r.rows.map(row => row.map(v => (v === null ? '' : String(v))).join('|'));
      return JSON.stringify({ ok: true, lines, message: r.message ?? null });
    } catch (e: any) {
      return JSON.stringify({ ok: false, lines: [], error: errorText(e) });
    }
  }

  /* A copy of the header as it is in the bytes, without checking the other one. */
  function copy(bytes: Uint8Array, at: number) {
    const h = bytes.slice(at, at + 48);
    const sum = ref.walChecksum(h, 0, 40, [0, 0], false);
    return {
      change: getU32LE(h, 8), frames: getU32LE(h, 16), pages: getU32LE(h, 20),
      salt1: getU32(h, 32), salt2: getU32(h, 36), bigEndian: h[13] === 1,
      valid: h[12] === 1 && sum[0] === getU32LE(h, 40) && sum[1] === getU32LE(h, 44),
    };
  }

  /* The -wal frames as they are in the file, checked with the reference: the page, the commit, and
     whether the salt and the checksum match. The hash table slot comes from the index, for the
     frames it has. */
  function frames(shm: Shm, header: WalIndexHeader | null) {
    const file = log!.wal;
    const out: { frame: number; page: number; commit: number; valid: boolean; slot: number | null }[] = [];
    if (file.size < WAL_HEADER) return { magic: null, salt1: 0, salt2: 0, sequence: 0, frames: out, more: 0 };
    const head = file.read(0, WAL_HEADER);
    const magic = getU32(head, 0);
    const big = magic === WAL_MAGIC_BE;
    let sum = ref.walChecksum(head, 0, 24, [0, 0], big);
    let ok = (magic === WAL_MAGIC_BE || magic === WAL_MAGIC_LE) && sum[0] === getU32(head, 24) && sum[1] === getU32(head, 28);
    const total = Math.floor((file.size - WAL_HEADER) / FRAME_SIZE);
    for (let k = 1; k <= Math.min(total, 120); k++) {
      const f = file.read(Wal.offset(k), FRAME_SIZE);
      const page = getU32(f, 0);
      ok = ok && getU32(f, 8) === getU32(head, 16) && getU32(f, 12) === getU32(head, 20);
      if (ok) {
        sum = ref.walChecksum(f, 0, 8, sum, big);
        sum = ref.walChecksum(f, FRAME_HEADER, PAGE_SIZE, sum, big);
        ok = sum[0] === getU32(f, 16) && sum[1] === getU32(f, 20);
      }
      let slot: number | null = null;
      if (header && k <= header.frames) {
        const block = shmBlockOf(k);
        const bytes = shm.block(block);
        const position = k - shmZero(block);
        for (let s = (page * 383) & (SHM_SLOTS - 1), n = 0; n < SHM_SLOTS; s = (s + 1) & (SHM_SLOTS - 1), n++) {
          const v = getU16LE(bytes, SHM_HASH + 2 * s);
          if (v === 0) break;
          if (v === position) {
            slot = s;
            break;
          }
        }
      }
      out.push({ frame: k, page, commit: getU32(f, 4), valid: ok, slot });
    }
    return { magic: big ? 'big' : magic === WAL_MAGIC_LE ? 'little' : null, salt1: getU32(head, 16), salt2: getU32(head, 20),
             sequence: getU32(head, 12), frames: out, more: Math.max(total - 120, 0) };
  }

  /* The -shm and the -wal now, read from the bytes, and this process's transaction. */
  function state(): string {
    const shm = log!.shm;
    const bytes = shm.block(0);
    const header = ref.shmReadHeader(shm);
    const info = shmInfo(shm);
    return JSON.stringify({
      copies: [copy(bytes, 0), copy(bytes, 48)],
      backfill: info.backfill,
      attempted: info.attempted,
      marks: info.marks.map(m => (m === SHM_NOT_USED ? null : m)),
      log: frames(shm, header),
      engine: { slot: log!.slot, writing: log!.writing, frames: log!.slot >= 0 ? log!.header!.frames : null, transaction: db!.inTransaction('A') },
    });
  }

  return { open, close, exec, state };
})();
