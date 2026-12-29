/* O banco como um processo entre outros: o mesmo arquivo, o mesmo -wal e o mesmo -shm que o
   /usr/bin/sqlite3 abre ao mesmo tempo, coordenados como o SQLite coordena. Não é peça do aluno:
   chama as peças pelo nome (o WAL da parte 4 e o índice do checkpoint 19), e no laboratório Dois
   processos elas podem ser as dele.

   O que o Swift entrega, em __host: o arquivo do banco e o -wal como HostFile, o -shm mapeado na
   memória com as travas de byte do POSIX, e se este processo foi o primeiro a abri-lo. A trava
   SHARED no arquivo do banco e a trava do -shm que diz "há alguém aqui" ficam com o Swift. */

interface HostFile {
  size(): number;
  read(offset: number, length: number): Uint8Array;
  write(offset: number, bytes: Uint8Array): void;
  sync(): void;
  truncate(size: number): void;
}

/* O -wal de verdade com a cara do WalFile, para walAppend e walOpen não saberem a diferença. */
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

/* Um processo ligado ao log dividido. Para o pager, tem a cara de um Disk: lê cada página pelo
   snapshot da transação de leitura aberta, e o que o pager grava fica guardado até o commit. */
class SharedWal {
  /* O cabeçalho do índice como estava ao começar a última transação de leitura. */
  header: WalIndexHeader | null = null;
  /* A marca de leitor cuja trava este processo segura, ou -1 fora de uma transação. */
  slot = -1;
  /* O primeiro quadro que ainda não foi copiado para o arquivo do banco quando a leitura começou. */
  minFrame = 1;
  writing = false;
  readonly pending = new Map<number, Uint8Array>();
  readonly wal: HostWalFile;

  constructor(readonly db: HostFile, wal: HostFile, readonly shm: Shm) {
    this.wal = new HostWalFile(wal);
  }

  /* ---------- A cara de Disk ---------- */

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

  /* ---------- O cabeçalho e a ordem das gravações ----------
     Quem vê o cabeçalho novo tem de ver também os quadros que ele anuncia no índice. Sem a
     barreira, um núcleo ARM pode mostrar a outro o cabeçalho antes das entradas, e o leitor leria
     do arquivo do banco uma página que já mudou. O SQLite põe a sua entre as duas cópias
     (walShmBarrier); aqui as cópias são da peça do aluno, então ela fica em volta. Entre as
     cópias ela não faz falta: um cabeçalho pela metade tem cópias diferentes ou a soma errada. */

  private readHeader(): WalIndexHeader | null {
    const h = shmReadHeader(this.shm);
    this.shm.barrier();
    return h;
  }

  private publish(header: WalIndexHeader): void {
    this.shm.barrier();
    shmWriteHeader(this.shm, header);
  }

  /* ---------- Leitura ---------- */

  /* Abre uma transação de leitura e diz se o banco mudou desde a anterior: aí o cache do pager
     ficou velho. Nada aqui espera: uma corrida perdida para outro processo é tentada de novo, e
     depois de muitas o processo desiste com "database is locked". */
  beginRead(): boolean {
    for (let tries = 0; tries < 100; tries++) {
      const h = this.readHeader();
      if (!h) {
        this.recover();
        continue;
      }
      const slot = shmBeginRead(this.shm, h.frames);
      if (slot < 0) continue;
      // Depois da trava, o cabeçalho ainda tem de ser o mesmo: senão a marca pode não proteger o
      // que este leitor vai ler.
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

  /* ---------- Escrita ---------- */

  /* Um escritor por vez, e só a partir do log mais novo: se outro processo fez commit depois que
     esta leitura começou, escrever passaria por cima do que ela não viu (SQLITE_BUSY_SNAPSHOT). */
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

  /* Os quadros da transação no fim do -wal, os números de página no índice, e o cabeçalho novo
     por último: só então os outros processos passam a vê-la. */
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
      // O log recomeça: sais novos tornam inválido todo quadro velho que ainda esteja no arquivo.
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

  /* Se a leitura começou com tudo já copiado para o banco (a marca 0) e ninguém lê o log, o
     primeiro commit recomeça o -wal do quadro 1, como o walRestartLog do SQLite. Precisa das
     marcas 1 a 4 sozinho: um leitor numa delas ainda pode ler os quadros velhos. */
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

  /* Um processo que morreu no meio de uma transação pode ter deixado no índice quadros depois do
     último commit. Eles saem antes de o próximo escritor usar as mesmas posições. */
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

  /* Copia para o arquivo do banco o que nenhum leitor ainda precisa ler do log, como o modo
     PASSIVE: não espera ninguém. Devolve as três colunas do PRAGMA wal_checkpoint. */
  checkpoint(): [number, number, number] {
    const locks = this.shm.locks;
    if (!locks.exclusive(WAL_CKPT_LOCK)) return [1, -1, -1];
    try {
      const h = this.readHeader();
      if (!h) return [1, -1, -1];
      const b = this.shm.block(0);
      // O limite é o leitor mais antigo: uma marca menor que o log, com a trava segura por
      // alguém, para o checkpoint ali. Uma marca sem ninguém sobe até o fim do log.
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
      // Quem lê com a marca 0 lê o arquivo do banco direto: enquanto ele lê, nada se grava lá.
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

  /* ---------- Recuperação ---------- */

  /* O índice não tem cabeçalho válido: este processo é o primeiro a abrir o -shm, ou alguém
     morreu gravando o cabeçalho. O índice é refeito a partir do -wal, com a peça de recuperação,
     segurando o escritor, o checkpoint e a recuperação, para ninguém mexer no log enquanto isso. */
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

  /* Solta tudo: as travas são do processo, e o sistema as solta também quando ele morre. */
  close(): void {
    this.pending.clear();
    this.endWrite();
    this.endRead();
  }
}

/* A camada de comandos de sempre, com uma conexão só, por cima do log dividido. As transações
   passam a ser as do SharedWal; o resto (o SQL, o catálogo, as árvores) é o mesmo Database. */
class ProcessDatabase extends Database {
  log!: SharedWal;

  constructor(log: SharedWal, capacity: number) {
    log.beginRead();
    log.endRead();
    super(log as unknown as Disk, capacity);
    // O Database abriria o seu próprio log na memória ao ver os bytes 18 e 19 do cabeçalho. Aqui
    // o log mora embaixo, nos arquivos, e o pager só enxerga páginas.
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

/* O laboratório Dois processos: este banco é um dos processos; o outro é o sqlite3, que o Swift
   roda. Tudo volta como JSON. */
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

  /* As linhas como o sqlite3 as imprime no modo de lista: colunas separadas por |, NULL vazio. */
  function exec(sql: string, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    try {
      const r = db!.exec(sql, 'A');
      const lines = r.rows.map(row => row.map(v => (v === null ? '' : String(v))).join('|'));
      return JSON.stringify({ ok: true, lines, message: r.message ?? null });
    } catch (e: any) {
      const known = e instanceof SQLError || e instanceof BusyError;
      return JSON.stringify({ ok: false, lines: [], error: known ? e.message : `${e?.name ?? 'Error'}: ${e?.message ?? e}` });
    }
  }

  /* Uma cópia do cabeçalho como está nos bytes, sem conferir a outra. */
  function copy(bytes: Uint8Array, at: number) {
    const h = bytes.slice(at, at + 48);
    const sum = ref.walChecksum(h, 0, 40, [0, 0], false);
    return {
      change: getU32LE(h, 8), frames: getU32LE(h, 16), pages: getU32LE(h, 20),
      salt1: getU32(h, 32), salt2: getU32(h, 36), bigEndian: h[13] === 1,
      valid: h[12] === 1 && sum[0] === getU32LE(h, 40) && sum[1] === getU32LE(h, 44),
    };
  }

  /* Os quadros do -wal como estão no arquivo, conferidos com a referência: a página, o commit, e
     se o sal e a soma batem. A vaga da tabela de hash vem do índice, para os quadros que ele tem. */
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

  /* O -shm e o -wal agora, lidos dos bytes, e a transação deste processo. */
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
