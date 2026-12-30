// Testes do checkpoint. O arquivo do banco é um Disk cujas páginas são cheias de um byte só, o log
// é gravado pelo walAppend de referência, e toda gravação e sync do disco é registrado.

function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

// Um arquivo de banco de `count` páginas, a página n cheia do byte n.
function diskOf(count: number): Disk {
  const disk = new Disk();
  for (let n = 1; n <= count; n++) disk.write(n, pageOf(n));
  return disk;
}

// Acrescenta um commit por entrada: { 2: 21 } grava a página 2 cheia de 21.
function commit(wal: Wal, pages: Record<number, number>, dbSize: number): void {
  walAppend(wal, Object.entries(pages).map(([page, fill]) => ({ page: Number(page), data: pageOf(fill) })), dbSize);
}

// O byte de cada página do disco, lido sem contar como leitura.
function fills(disk: Disk): number[] {
  return Array.from({ length: disk.pageCount() }, (_, i) => disk.peek(i + 1)[0]);
}

// O que acontece com o disco daqui em diante: 'w2' para uma gravação da página 2, 'sync' para um sync.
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

test('A versão mais nova de cada página volta para o arquivo do banco', (t, P) => {
  const disk = diskOf(4);
  const wal = new Wal();
  commit(wal, { 2: 21, 3: 31 }, 4);
  commit(wal, { 2: 22 }, 4);
  let copied = -1;
  t.do('walCheckpoint(wal, disk, 3)', () => { copied = P.walCheckpoint(wal, disk, 3); });
  t.expect('páginas copiadas', () => copied, 2);
  t.expect('byte das páginas 1 a 4', () => fills(disk), [1, 22, 31, 4]);
});

test('As páginas vão na ordem das páginas, e o arquivo cresce uma por vez', (t, P) => {
  const disk = diskOf(2);
  const wal = new Wal();
  commit(wal, { 4: 40 }, 4);
  commit(wal, { 3: 30, 2: 20 }, 4);
  const seen = watch(disk);
  t.do('walCheckpoint(wal, disk, 3)', () => P.walCheckpoint(wal, disk, 3));
  t.expect('o que o disco viu', () => seen, ['w2', 'w3', 'w4', 'sync']);
  t.expect('byte das páginas 1 a 4', () => fills(disk), [1, 20, 30, 40]);
});

test('A ordem das páginas é a dos números: 2, depois 9, depois 10', (t, P) => {
  const disk = diskOf(12);
  const wal = new Wal();
  for (const page of [10, 2, 11, 9]) commit(wal, { [page]: page + 100 }, 12);
  const seen = watch(disk);
  t.do('walCheckpoint(wal, disk, 4)', () => P.walCheckpoint(wal, disk, 4));
  t.expect('o que o disco viu', () => seen, ['w2', 'w9', 'w10', 'w11', 'sync']);
});

test('Nada novo para copiar: nenhuma gravação e nenhum sync', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 20 }, 3);
  const seen = watch(disk);
  t.expect('walCheckpoint(wal, disk, 1)', () => P.walCheckpoint(wal, disk, 1), 1);
  t.expect('o que o disco viu', () => seen.join(' '), 'w2 sync');
  const quiet = new Wal();
  commit(quiet, { 2: 20 }, 3);
  quiet.readers.push({ mark: 1 });
  t.do('um log cujo único quadro já foi copiado: backfilled = 1', () => { quiet.backfilled = 1; });
  const later = watch(disk);
  t.expect('walCheckpoint(log, disk, 1)', () => P.walCheckpoint(quiet, disk, 1), 0);
  t.expect('o que o disco viu', () => later.join(' '), '');
});

test('Um limite antes do fim copia só o que veio antes dele', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  commit(wal, { 2: 22 }, 3);
  t.expect('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2), 2);
  t.expect('byte das páginas 1 a 3', () => fills(disk), [1, 21, 31]);
  t.expect('wal.backfilled', () => wal.backfilled, 2);
  t.expect('wal.frames: o log não recomeçou', () => wal.frames, 3);
  t.expect('walFind(wal, 2, 3)', () => walFind(wal, 2, 3), 3);
});

test('Um segundo checkpoint copia só os quadros depois de backfilled', (t, P) => {
  const disk = diskOf(4);
  const wal = new Wal();
  commit(wal, { 2: 21, 3: 31 }, 4);
  commit(wal, { 4: 41 }, 4);
  t.expect('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2), 2);
  commit(wal, { 2: 22 }, 4);
  const seen = watch(disk);
  t.expect('walCheckpoint(wal, disk, 4)', () => P.walCheckpoint(wal, disk, 4), 2);
  t.expect('o que o disco viu', () => seen, ['w2', 'w4', 'sync']);
  t.expect('byte das páginas 1 a 4', () => fills(disk), [1, 22, 31, 41]);
});

test('Quando tudo foi copiado e ninguém lê, o log recomeça', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  const before = { seq: wal.checkpointSeq, salt1: wal.salt1, salt2: wal.salt2 };
  t.do('walCheckpoint(wal, disk, 2)', () => P.walCheckpoint(wal, disk, 2));
  t.expect('quadros, backfilled, tamanho do índice e soma', () => [wal.frames, wal.backfilled, wal.index.size, wal.checksum], [0, 0, 0, [0, 0]]);
  t.expect('número do checkpoint: um a mais', () => wal.checkpointSeq, before.seq + 1);
  t.expect('sal 1: um a mais', () => wal.salt1, (before.salt1 + 1) >>> 0);
  t.expect('sal 2: um novo, de nextSalt()', () => wal.salt2 === __salt.seed && wal.salt2 !== before.salt2, true);
  t.expect('wal.dbSize fica', () => wal.dbSize, 3);
});

test('O disco é sincronizado antes de o log recomeçar', (t, P) => {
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
  t.expect('na hora do sync: wal.frames, os quadros das páginas 2 e 3, e se os sais são os antigos', () => seen, [[2, 1, 2, true]]);
  t.expect('wal.frames no fim', () => wal.frames, 0);
});

test('Com todas as páginas já copiadas, o log recomeça quando o leitor sai', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  wal.readers.push({ mark: 1 });
  t.expect('walCheckpoint(wal, disk, 1), com um leitor', () => P.walCheckpoint(wal, disk, 1), 1);
  t.expect('wal.frames: o leitor ainda usa o log', () => wal.frames, 1);
  t.do('o leitor sai', () => { wal.readers.length = 0; });
  t.expect('walCheckpoint(wal, disk, 1): não há mais o que copiar', () => P.walCheckpoint(wal, disk, 1), 0);
  t.expect('wal.frames, wal.backfilled', () => [wal.frames, wal.backfilled], [0, 0]);
});

test('Um leitor impede o log de recomeçar', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  wal.readers.push({ mark: 1 });
  t.expect('walCheckpoint(wal, disk, 1)', () => P.walCheckpoint(wal, disk, 1), 1);
  t.expect('byte das páginas 1 a 3', () => fills(disk), [1, 21, 3]);
  t.expect('quadros e backfilled', () => [wal.frames, wal.backfilled], [1, 1]);
});

test('backfilled nunca volta', (t, P) => {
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

test('Depois de recomeçar, o próximo commit grava um cabeçalho novo e os quadros velhos deixam de contar', (t, P) => {
  const disk = diskOf(3);
  const wal = new Wal();
  commit(wal, { 2: 21 }, 3);
  commit(wal, { 3: 31 }, 3);
  commit(wal, { 2: 22 }, 3);
  t.do('walCheckpoint(wal, disk, 3)', () => P.walCheckpoint(wal, disk, 3));
  t.do('commit da página 3 cheia de 32', () => commit(wal, { 3: 32 }, 3));
  const reopened = () => walOpen(WalFile.fromBytes(wal.file.bytes()));
  t.expect('quadros depois do walOpen do arquivo', () => reopened().frames, 1);
  t.expect('sal 1 no cabeçalho novo', () => reopened().salt1, wal.salt1);
  t.expect('byte das páginas 1 a 3', () => fills(disk), [1, 22, 31]);
});
