/* The WAL index, SQLite's -shm, as it is on disk: it is how different processes share the same log.
   Before the marker comes what is ready-made (the sizes, the header, the locks and an in-memory
   -shm for the tests); after it, the reference pieces of checkpoint 19.

   The -shm is made of 32 KB blocks. Block 0 starts with 136 bytes: two copies of the header (48
   bytes each) and the checkpoint information (40 bytes), with the reader marks. After that, every
   block holds the page number of each frame and a hash table that leads from a page to its frames.
   Everything in machine order, little-endian on a Mac, except the salts, which are copied from the
   -wal byte by byte. */

var SHM_BLOCK = 32768;
/* The two copies of the header and the checkpoint information, at the start of block 0. */
var SHM_HEADER = 136;
/* How many frames fit in a block; in block 0, the 136 bytes at the start take the place of 34. */
var SHM_FRAMES = 4096;
var SHM_FRAMES_FIRST = 4062;
/* The hash table starts after the 4096 page numbers and has 8192 slots of 16 bits. */
var SHM_HASH = 16384;
var SHM_SLOTS = 8192;
/* A read mark that nobody uses. */
var SHM_NOT_USED = 0xffffffff;
/* How many read marks there are. */
var SHM_READERS = 5;
var WAL_INDEX_VERSION = 3007000;

/* The checkpoint information, after the two copies of the header. */
var ShmInfo = {
  BACKFILL: 96,
  READ_MARK: 100,
  LOCKS: 120,
  BACKFILL_ATTEMPTED: 128,
};

/* The eight locks live in bytes 120 to 127 of the -shm, one per byte. */
var WAL_WRITE_LOCK = 0;
var WAL_CKPT_LOCK = 1;
var WAL_RECOVER_LOCK = 2;
function WAL_READ_LOCK(i: number): number {
  return 3 + i;
}

/* ---------- Little-endian ---------- */

function getU16LE(b: Uint8Array, at: number): number {
  return b[at] | (b[at + 1] << 8);
}

function putU16LE(b: Uint8Array, at: number, v: number): void {
  b[at] = v & 255;
  b[at + 1] = (v >> 8) & 255;
}

function getU32LE(b: Uint8Array, at: number): number {
  return (b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24)) >>> 0;
}

function putU32LE(b: Uint8Array, at: number, v: number): void {
  b[at] = v & 255;
  b[at + 1] = (v >>> 8) & 255;
  b[at + 2] = (v >>> 16) & 255;
  b[at + 3] = (v >>> 24) & 255;
}

/* ---------- The header ---------- */

/* The index header, the way the pieces read and write it. */
interface WalIndexHeader {
  /* Goes up on every commit: readers know the database changed. */
  change: number;
  /* The -wal checksums are big-endian. */
  bigEndian: boolean;
  /* The last frame of the last commit, the mxFrame. */
  frames: number;
  /* How many pages the database has at that commit. */
  pages: number;
  /* The running checksum after frame `frames`. */
  checksum: [number, number];
  salt1: number;
  salt2: number;
}

function sameHeader(a: WalIndexHeader, b: WalIndexHeader): boolean {
  return a.change === b.change && a.bigEndian === b.bigEndian && a.frames === b.frames && a.pages === b.pages
    && a.checksum[0] === b.checksum[0] && a.checksum[1] === b.checksum[1] && a.salt1 === b.salt1 && a.salt2 === b.salt2;
}

/* ---------- The locks ----------
   POSIX byte locks (fcntl): several shared or one exclusive per byte, and never a wait. Asking for
   what another process does not allow returns false right away, and the caller decides whether to
   try again or answer "database is locked". Within a process, asking again changes the type. */
interface ShmLocks {
  shared(lock: number): boolean;
  exclusive(lock: number): boolean;
  unlock(lock: number): void;
}

/* A process's -shm: the blocks, as memory that every process sees, and the locks. */
interface Shm {
  /* Block i, with 32,768 bytes; a block that does not exist yet starts out zeroed. */
  block(i: number): Uint8Array;
  locks: ShmLocks;
  /* Everything this process wrote before this point shows up to the others before what it writes
     afterwards, and the same goes for what it reads. On an ARM processor this does not come for
     free. */
  barrier(): void;
}

/* An in-memory -shm, shared by fake processes: the tests and the lab model. Each process gets its
   Shm with attach(name); the blocks are the same for all, the locks belong to whoever asked for
   them. */
class ShmFile {
  private blocks: Uint8Array[] = [];
  private holders: { exclusive: string | null; shared: Set<string> }[] = [];

  constructor() {
    for (let i = 0; i < 8; i++) this.holders.push({ exclusive: null, shared: new Set() });
  }

  attach(owner: string): Shm {
    const file = this;
    return {
      block(i: number): Uint8Array {
        while (file.blocks.length <= i) file.blocks.push(new Uint8Array(SHM_BLOCK));
        return file.blocks[i];
      },
      // The fake processes run one at a time: there is nothing to order.
      barrier(): void {},
      locks: {
        shared(lock: number): boolean {
          const h = file.holders[lock];
          if (h.exclusive !== null && h.exclusive !== owner) return false;
          h.exclusive = null;
          h.shared.add(owner);
          return true;
        },
        exclusive(lock: number): boolean {
          const h = file.holders[lock];
          if (h.exclusive !== null && h.exclusive !== owner) return false;
          for (const other of h.shared) if (other !== owner) return false;
          h.shared.delete(owner);
          h.exclusive = owner;
          return true;
        },
        unlock(lock: number): void {
          const h = file.holders[lock];
          if (h.exclusive === owner) h.exclusive = null;
          h.shared.delete(owner);
        },
      },
    };
  }

  /* Who holds the lock now: exclusive "A" becomes "A!", shared stays just "A". */
  held(lock: number): string[] {
    const h = this.holders[lock];
    return h.exclusive !== null ? [h.exclusive + '!'] : [...h.shared].sort();
  }
}

/* The block of frame k, and the number that added to its position in the block (from 1 on) gives k. */
function shmBlockOf(frame: number): number {
  return frame <= SHM_FRAMES_FIRST ? 0 : 1 + Math.floor((frame - SHM_FRAMES_FIRST - 1) / SHM_FRAMES);
}

function shmZero(block: number): number {
  return block === 0 ? 0 : SHM_FRAMES_FIRST + (block - 1) * SHM_FRAMES;
}

/* The page that frame k holds, read from its block's page list. */
function shmPageOf(shm: Shm, frame: number): number {
  const block = shmBlockOf(frame);
  return getU32LE(shm.block(block), (block === 0 ? SHM_HEADER : 0) + 4 * (frame - shmZero(block) - 1));
}

/* The reader marks and what the checkpoint has already copied. */
function shmInfo(shm: Shm): { backfill: number; attempted: number; marks: number[] } {
  const b = shm.block(0);
  const marks: number[] = [];
  for (let i = 0; i < SHM_READERS; i++) marks.push(getU32LE(b, ShmInfo.READ_MARK + 4 * i));
  return { backfill: getU32LE(b, ShmInfo.BACKFILL), attempted: getU32LE(b, ShmInfo.BACKFILL_ATTEMPTED), marks };
}

/* ---------- Checkpoint 19 ---------- */

// en: Other processes cannot see this program's objects, only files. SQLite's processes share
// en: the log through the -shm: a header that says how far the log goes, an index that finds the
// en: frames of a page without reading the -wal, and marks with locks that tell the checkpoint
// en: where to stop.
// pt: Outros processos não enxergam os objetos deste programa, só arquivos. Os processos do SQLite
// pt: dividem o log pelo -shm: um cabeçalho que diz até onde o log vai, um índice que acha os
// pt: quadros de uma página sem ler o -wal, e marcas com travas que dizem ao checkpoint onde parar.

// en: Where frame `frame` goes: its page number in the block's list, and a slot in the block's
// en: hash table that points back to that position. A slot already taken moves to the next one.
// pt: Onde o quadro `frame` vai: o número da página na lista do bloco, e uma vaga na tabela de
// pt: hash do bloco que aponta de volta para essa posição. Vaga ocupada passa para a seguinte.
function shmAppend(shm: Shm, frame: number, page: number): void {
  const block = shmBlockOf(frame);
  const list = block === 0 ? SHM_HEADER : 0;
  const bytes = shm.block(block);
  const position = frame - shmZero(block);
  // en: The first frame of a block starts it clean: what is there is from an older log.
  // pt: O primeiro quadro de um bloco o começa limpo: o que está lá é de um log mais velho.
  if (position === 1) bytes.fill(0, list);
  putU32LE(bytes, list + 4 * (position - 1), page);
  let slot = (page * 383) & (SHM_SLOTS - 1);
  while (getU16LE(bytes, SHM_HASH + 2 * slot) !== 0) slot = (slot + 1) & (SHM_SLOTS - 1);
  putU16LE(bytes, SHM_HASH + 2 * slot, position);
}

// en: The newest frame from `min` to `max` that holds `page`, or 0. Newer blocks first; inside a
// en: block, every slot from the page's hash up to an empty one.
// pt: O quadro mais novo de `min` a `max` que guarda `page`, ou 0. Os blocos mais novos primeiro;
// pt: dentro de um bloco, cada vaga do hash da página até uma vazia.
function shmFind(shm: Shm, page: number, min: number, max: number): number {
  if (max < min) return 0;
  for (let block = shmBlockOf(max); block >= shmBlockOf(Math.max(min, 1)); block--) {
    const zero = shmZero(block);
    const list = block === 0 ? SHM_HEADER : 0;
    const bytes = shm.block(block);
    let found = 0;
    for (let slot = (page * 383) & (SHM_SLOTS - 1); ; slot = (slot + 1) & (SHM_SLOTS - 1)) {
      const position = getU16LE(bytes, SHM_HASH + 2 * slot);
      if (position === 0) break;
      const frame = zero + position;
      if (frame >= min && frame <= max && frame > found && getU32LE(bytes, list + 4 * (position - 1)) === page) found = frame;
    }
    if (found > 0) return found;
  }
  return 0;
}

// en: The header goes in twice: the second copy first, then the first. A reader compares the two,
// en: so it can tell a header that was being written from one that is whole.
// pt: O cabeçalho entra duas vezes: a segunda cópia primeiro, depois a primeira. Quem lê compara
// pt: as duas, e assim distingue um cabeçalho que estava sendo gravado de um inteiro.
function shmWriteHeader(shm: Shm, header: WalIndexHeader): void {
  const h = new Uint8Array(48);
  putU32LE(h, 0, WAL_INDEX_VERSION);
  putU32LE(h, 8, header.change);
  h[12] = 1;
  h[13] = header.bigEndian ? 1 : 0;
  putU16LE(h, 14, PAGE_SIZE);
  putU32LE(h, 16, header.frames);
  putU32LE(h, 20, header.pages);
  putU32LE(h, 24, header.checksum[0]);
  putU32LE(h, 28, header.checksum[1]);
  // en: The salts keep the -wal's byte order: SQLite copies those 8 bytes as they are.
  // pt: Os sais ficam na ordem do -wal: o SQLite copia esses 8 bytes como estão.
  putU32(h, 32, header.salt1);
  putU32(h, 36, header.salt2);
  // en: The checksum of the first 40 bytes, read as words in the machine's order.
  // pt: A soma dos 40 primeiros bytes, lidos como palavras na ordem da máquina.
  const sum = walChecksum(h, 0, 40, [0, 0], false);
  putU32LE(h, 40, sum[0]);
  putU32LE(h, 44, sum[1]);
  const bytes = shm.block(0);
  bytes.set(h, 48);
  bytes.set(h, 0);
}

// en: The header, or null when the two copies differ, the header was never written, or its
// en: checksum does not match. Whoever gets null tries again or rebuilds the index.
// pt: O cabeçalho, ou null quando as duas cópias diferem, o cabeçalho nunca foi gravado ou a soma
// pt: não bate. Quem recebe null tenta de novo ou refaz o índice.
function shmReadHeader(shm: Shm): WalIndexHeader | null {
  const bytes = shm.block(0);
  const h = bytes.slice(0, 48);
  for (let i = 0; i < 48; i++) {
    if (bytes[48 + i] !== h[i]) return null;
  }
  if (h[12] === 0) return null;
  const sum = walChecksum(h, 0, 40, [0, 0], false);
  if (sum[0] !== getU32LE(h, 40) || sum[1] !== getU32LE(h, 44)) return null;
  return {
    change: getU32LE(h, 8),
    bigEndian: h[13] === 1,
    frames: getU32LE(h, 16),
    pages: getU32LE(h, 20),
    checksum: [getU32LE(h, 24), getU32LE(h, 28)],
    salt1: getU32(h, 32),
    salt2: getU32(h, 36),
  };
}

// en: A reader that will see the log up to frame `frames` picks a read mark and holds its lock
// en: shared until it ends. Mark 0 means "only the database file", when the checkpoint has copied
// en: everything. Otherwise the reader uses the largest mark not past `frames`, and first tries to
// en: move a mark up to `frames`. It returns the mark's number, or -1 to try again.
// pt: Um leitor que vai ver o log até o quadro `frames` escolhe uma marca de leitor e segura a
// pt: trava dela compartilhada até terminar. A marca 0 quer dizer "só o arquivo do banco", quando
// pt: o checkpoint copiou tudo. Senão o leitor usa a maior marca que não passa de `frames`, e antes
// pt: tenta subir uma marca até `frames`. Devolve o número da marca, ou -1 para tentar de novo.
function shmBeginRead(shm: Shm, frames: number): number {
  const bytes = shm.block(0);
  if (getU32LE(bytes, ShmInfo.BACKFILL) === frames) {
    return shm.locks.shared(WAL_READ_LOCK(0)) ? 0 : -1;
  }
  let best = 0;
  let mark = 0;
  for (let i = 1; i < SHM_READERS; i++) {
    const m = getU32LE(bytes, ShmInfo.READ_MARK + 4 * i);
    if (m >= mark && m <= frames) {
      best = i;
      mark = m;
    }
  }
  if (best === 0 || mark < frames) {
    // en: Changing a mark needs its lock alone: a mark someone reads with cannot move.
    // pt: Mudar uma marca pede a trava dela sozinha: uma marca com que alguém lê não pode mudar.
    for (let i = 1; i < SHM_READERS; i++) {
      if (shm.locks.exclusive(WAL_READ_LOCK(i))) {
        putU32LE(bytes, ShmInfo.READ_MARK + 4 * i, frames);
        shm.locks.unlock(WAL_READ_LOCK(i));
        best = i;
        mark = frames;
        break;
      }
    }
  }
  if (best === 0) return -1;
  if (!shm.locks.shared(WAL_READ_LOCK(best))) return -1;
  // en: Between choosing and locking, a checkpoint may have moved the mark.
  // pt: Entre escolher e travar, um checkpoint pode ter mudado a marca.
  if (getU32LE(bytes, ShmInfo.READ_MARK + 4 * best) !== mark) {
    shm.locks.unlock(WAL_READ_LOCK(best));
    return -1;
  }
  return best;
}
