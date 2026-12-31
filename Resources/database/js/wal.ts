/* The reference pieces of part 4, the crash. The WAL is SQLite's, byte for byte: sqlite3 recovers
   what these pieces write, and the recovery reads what sqlite3 writes. Each snippet between two
   "Checkpoint N" markers is the solution of a checkpoint. */

/* ---------- Checkpoint 13 ---------- */

// en: Write-ahead log: a commit never touches the database file. The new version of each page
// en: goes to the end of the -wal file as a frame, the last frame of the transaction says "commit",
// en: and one sync makes the whole transaction durable at once.
// pt: Log de escrita antecipada: um commit nunca toca o arquivo do banco. A versão nova de cada
// pt: página vai para o fim do arquivo -wal como um quadro, o último quadro da transação diz
// pt: "commit", e um sync só deixa a transação inteira gravada de uma vez.

// en: SQLite's checksum: the bytes as 32-bit words, two at a time, each sum feeding the other.
// en: It continues from `previous`, so every frame depends on all the frames before it.
// pt: A soma do SQLite: os bytes como palavras de 32 bits, duas por vez, cada soma alimentando a
// pt: outra. Ela continua de `previous`, e assim cada quadro depende de todos os anteriores.
function walChecksum(bytes: Uint8Array, at: number, length: number, previous: [number, number], bigEndian: boolean): [number, number] {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let [s0, s1] = previous;
  for (let i = at; i < at + length; i += 8) {
    // en: >>> 0 keeps each sum in 32 bits, as the C code's unsigned overflow does.
    // pt: O >>> 0 mantém cada soma em 32 bits, como o estouro sem sinal do código em C.
    s0 = (s0 + view.getUint32(i, !bigEndian) + s1) >>> 0;
    s1 = (s1 + view.getUint32(i + 4, !bigEndian) + s0) >>> 0;
  }
  return [s0, s1];
}

function walAppend(wal: Wal, pages: { page: number; data: Uint8Array }[], dbSize: number): void {
  if (pages.length === 0) return;
  // en: An empty log starts with its header: magic, version, page size, checkpoint number, the
  // en: two salts, and the checksum of those 24 bytes.
  // pt: Um log vazio começa pelo cabeçalho: magic, versão, tamanho da página, número do
  // pt: checkpoint, os dois sais, e a soma desses 24 bytes.
  if (wal.frames === 0) {
    const header = new Uint8Array(WAL_HEADER);
    putU32(header, 0, WAL_MAGIC_BE);
    putU32(header, 4, WAL_VERSION);
    putU32(header, 8, PAGE_SIZE);
    putU32(header, 12, wal.checkpointSeq);
    putU32(header, 16, wal.salt1);
    putU32(header, 20, wal.salt2);
    const sum = walChecksum(header, 0, 24, [0, 0], true);
    putU32(header, 24, sum[0]);
    putU32(header, 28, sum[1]);
    wal.file.write(0, header);
    wal.bigEndian = true;
    wal.checksum = sum;
  }
  let sum = wal.checksum;
  let k = wal.frames;
  for (let i = 0; i < pages.length; i++) {
    k++;
    const frame = new Uint8Array(FRAME_SIZE);
    putU32(frame, 0, pages[i].page);
    // en: Only the last frame of the transaction carries the size of the database: it is the commit.
    // pt: Só o último quadro da transação leva o tamanho do banco: ele é o commit.
    putU32(frame, 4, i === pages.length - 1 ? dbSize : 0);
    putU32(frame, 8, wal.salt1);
    putU32(frame, 12, wal.salt2);
    frame.set(pages[i].data, FRAME_HEADER);
    sum = walChecksum(frame, 0, 8, sum, wal.bigEndian);
    sum = walChecksum(frame, FRAME_HEADER, PAGE_SIZE, sum, wal.bigEndian);
    putU32(frame, 16, sum[0]);
    putU32(frame, 20, sum[1]);
    wal.file.write(Wal.offset(k), frame);
  }
  wal.file.sync();
  // en: After the sync the transaction is durable, and only then do readers get to see it.
  // pt: Depois do sync a transação está gravada, e só então os leitores passam a vê-la.
  for (let i = 0; i < pages.length; i++) {
    const frame = wal.frames + 1 + i;
    const list = wal.index.get(pages[i].page);
    if (list) list.push(frame);
    else wal.index.set(pages[i].page, [frame]);
  }
  wal.frames = k;
  wal.checksum = sum;
  wal.dbSize = dbSize;
}

/* ---------- Checkpoint 14 ---------- */

// en: After a crash, the log is read from the start. A frame counts only if its salts match the
// en: header and its checksum matches the running sum; the first one that fails ends the log.
// en: Frames after the last commit belong to a transaction that never finished and are ignored.
// pt: Depois de uma queda, o log é lido do começo. Um quadro só vale se os sais baterem com o
// pt: cabeçalho e a soma bater com a soma corrente; o primeiro que falha encerra o log. Quadros
// pt: depois do último commit são de uma transação que não terminou, e ficam de fora.

function walOpen(file: WalFile): Wal {
  const wal = new Wal(file);
  if (file.size < WAL_HEADER) return wal;
  const header = file.read(0, WAL_HEADER);
  const magic = getU32(header, 0);
  if (magic !== WAL_MAGIC_BE && magic !== WAL_MAGIC_LE) return wal;
  const bigEndian = magic === WAL_MAGIC_BE;
  if (getU32(header, 4) !== WAL_VERSION || getU32(header, 8) !== PAGE_SIZE) return wal;
  const start = walChecksum(header, 0, 24, [0, 0], bigEndian);
  if (start[0] !== getU32(header, 24) || start[1] !== getU32(header, 28)) return wal;

  wal.bigEndian = bigEndian;
  wal.checkpointSeq = getU32(header, 12);
  wal.salt1 = getU32(header, 16);
  wal.salt2 = getU32(header, 20);
  wal.checksum = start;
  let sum = start;
  // en: Frames of the transaction being read, waiting for its commit frame.
  // pt: Quadros da transação que está sendo lida, esperando o quadro de commit dela.
  let pending: { page: number; frame: number }[] = [];
  for (let k = 1; Wal.offset(k) + FRAME_SIZE <= file.size; k++) {
    const frame = file.read(Wal.offset(k), FRAME_SIZE);
    const page = getU32(frame, 0);
    if (page === 0 || getU32(frame, 8) !== wal.salt1 || getU32(frame, 12) !== wal.salt2) break;
    sum = walChecksum(frame, 0, 8, sum, bigEndian);
    sum = walChecksum(frame, FRAME_HEADER, PAGE_SIZE, sum, bigEndian);
    if (sum[0] !== getU32(frame, 16) || sum[1] !== getU32(frame, 20)) break;
    pending.push({ page, frame: k });
    const commit = getU32(frame, 4);
    if (commit !== 0) {
      for (const p of pending) {
        const list = wal.index.get(p.page);
        if (list) list.push(p.frame);
        else wal.index.set(p.page, [p.frame]);
      }
      pending = [];
      wal.frames = k;
      wal.checksum = sum;
      wal.dbSize = commit;
    }
  }
  return wal;
}

// en: The newest frame that holds the page, among the first `limit` frames; 0 when none does and
// en: the page must come from the database file.
// pt: O quadro mais novo que guarda a página, entre os primeiros `limit` quadros; 0 quando nenhum
// pt: guarda e a página tem de vir do arquivo do banco.
function walFind(wal: Wal, page: number, limit: number): number {
  const frames = wal.index.get(page);
  if (!frames) return 0;
  for (let i = frames.length - 1; i >= 0; i--) {
    if (frames[i] <= limit) return frames[i];
  }
  return 0;
}

/* ---------- Checkpoint 15 ---------- */

// en: The checkpoint copies pages from the log back into the database file, so the log can start
// en: over. The order matters: the database must be synced before the log is reused, or a crash
// en: could leave the newest version of a page in neither file.
// pt: O checkpoint copia as páginas do log de volta para o arquivo do banco, para o log poder
// pt: recomeçar. A ordem importa: o banco precisa passar por um sync antes de o log ser reusado, ou
// pt: uma queda poderia deixar a versão mais nova de uma página em nenhum dos dois arquivos.

function walCheckpoint(wal: Wal, disk: Disk, limit: number): number {
  const copies: { page: number; frame: number }[] = [];
  for (const page of wal.index.keys()) {
    const frame = walFind(wal, page, limit);
    // en: A frame at or below `backfilled` is already in the database file.
    // pt: Um quadro até `backfilled` já está no arquivo do banco.
    if (frame > wal.backfilled) copies.push({ page, frame });
  }
  // en: In page order: the database file grows one page at a time.
  // pt: Na ordem das páginas: o arquivo do banco cresce uma página por vez.
  copies.sort((a, b) => a.page - b.page);
  for (const c of copies) disk.write(c.page, wal.frameData(c.frame));
  if (copies.length > 0) disk.sync();
  wal.backfilled = Math.max(wal.backfilled, limit);
  // en: Everything is in the database and nobody is reading the log: the next commit starts it
  // en: over, with new salts that make every old frame invalid.
  // pt: Tudo está no banco e ninguém lê o log: o próximo commit o recomeça, com sais novos que
  // pt: tornam inválido todo quadro antigo.
  if (wal.backfilled >= wal.frames && wal.readers.length === 0) {
    wal.frames = 0;
    wal.backfilled = 0;
    wal.index = new Map();
    wal.checksum = [0, 0];
    wal.checkpointSeq = (wal.checkpointSeq + 1) >>> 0;
    wal.salt1 = (wal.salt1 + 1) >>> 0;
    wal.salt2 = nextSalt();
  }
  return copies.length;
}

/* ---------- Checkpoint 16 ---------- */

// en: Readers do not wait for the writer. Each one takes a snapshot when it begins: the last frame
// en: committed at that moment, its mark. It reads every page as of that frame, even while a
// en: writer appends newer frames. Only one connection writes at a time, and only from the newest
// en: snapshot.
// pt: Leitores não esperam o escritor. Cada um tira um snapshot ao começar: o último quadro
// pt: confirmado naquele momento, a marca dele. Ele lê cada página como estava até aquele quadro,
// pt: mesmo enquanto um escritor acrescenta quadros mais novos. Só uma conexão escreve por vez, e
// pt: só a partir do snapshot mais novo.

function beginRead(wal: Wal): Snapshot {
  const snapshot = { mark: wal.frames };
  wal.readers.push(snapshot);
  return snapshot;
}

function endRead(wal: Wal, snapshot: Snapshot): void {
  const i = wal.readers.indexOf(snapshot);
  if (i >= 0) wal.readers.splice(i, 1);
}

function beginWrite(wal: Wal, snapshot: Snapshot): void {
  if (wal.writer !== null && wal.writer !== snapshot) throw new BusyError();
  // en: Someone committed after this snapshot began: writing from it would overwrite changes it
  // en: never saw. SQLite calls it SQLITE_BUSY_SNAPSHOT.
  // pt: Alguém fez commit depois que este snapshot começou: escrever a partir dele passaria por
  // pt: cima de mudanças que ele nunca viu. O SQLite chama isso de SQLITE_BUSY_SNAPSHOT.
  if (snapshot.mark !== wal.frames) throw new BusyError();
  wal.writer = snapshot;
}

function endWrite(wal: Wal, snapshot: Snapshot): void {
  if (wal.writer === snapshot) wal.writer = null;
}

// en: How far a checkpoint may copy: no further than the oldest reader, who may still need the old
// en: version of a page from the database file.
// pt: Até onde um checkpoint pode copiar: não além do leitor mais antigo, que ainda pode precisar da
// pt: versão velha de uma página no arquivo do banco.
function checkpointLimit(wal: Wal): number {
  let limit = wal.frames;
  for (const r of wal.readers) limit = Math.min(limit, r.mark);
  return limit;
}
