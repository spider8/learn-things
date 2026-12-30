// Testes da recuperação. Cada log é gravado pelo walAppend de referência, e depois estragado à mão
// como uma queda estraga, e aberto de novo só pelos bytes.

function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

// Um log com um commit por lista: commits([[2, 3], [2]]) grava as páginas 2 e 3, depois a 2 de novo.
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

test('Um arquivo vazio ou curto é um log vazio', (t, P) => {
  t.expect('walOpen de um log de um quadro', () => P.walOpen(copy(commits([[1]]))).frames, 1);
  t.expect('walOpen de um arquivo vazio', () => summary(P.walOpen(new WalFile())), nothing);
  const header = copy(commits([[1]])).read(0, 20);
  t.expect('walOpen de 20 bytes de um cabeçalho', () => summary(P.walOpen(WalFile.fromBytes(header))), nothing);
});

test('walOpen acha todo quadro confirmado', (t, P) => {
  const written = commits([[1, 2], [3], [2, 4, 1]]);
  let wal: Wal | null = null;
  t.do('wal = walOpen(file)', () => { wal = P.walOpen(copy(written)); });
  t.expect('quadros, dbSize e índice', () => summary(wal!), { frames: 6, dbSize: 4, index: [[1, [1, 6]], [2, [2, 4]], [3, [3]], [4, [5]]] });
  t.expect('sais e número do checkpoint', () => [wal!.salt1, wal!.salt2, wal!.checkpointSeq], [written.salt1, written.salt2, written.checkpointSeq]);
  t.expect('wal.checksum', () => wal!.checksum, written.checksum);
  t.expect('wal.bigEndian', () => wal!.bigEndian, true);
  t.expect('o arquivo é o que foi passado', () => wal!.file.size, written.file.size);
  // Numa página toda igual, as duas ordens dos bytes dão a mesma soma.
  const data = pageOf(7);
  data.set([1, 2, 3, 4]);
  t.do('grava a página 5, com bytes diferentes numa palavra', () => walAppend(written, [{ page: 5, data }], 5));
  t.expect('frames, aberto de novo', () => P.walOpen(copy(written)).frames, 7);
});

test('Uma transação sem quadro de commit fica de fora', (t, P) => {
  const written = commits([[1, 2], [3, 4, 5]]);
  const file = copy(written);
  t.do('cortar o arquivo antes do último quadro, o commit de [3, 4, 5]', () => file.truncate(Wal.offset(5)));
  t.expect('walOpen depois do corte', () => summary(P.walOpen(file)), { frames: 2, dbSize: 2, index: [[1, [1]], [2, [2]]] });
  t.expect('wal.checksum: a do quadro 2', () => P.walOpen(file).checksum,
    [getU32(file.read(Wal.offset(2) + 16, 4), 0), getU32(file.read(Wal.offset(2) + 20, 4), 0)]);
});

test('Um quadro cortado ao meio encerra o log', (t, P) => {
  const file = copy(commits([[1], [2], [3]]));
  t.do('cortar o arquivo no meio do quadro 3', () => file.truncate(Wal.offset(3) + 2000));
  t.expect('walOpen depois do corte', () => summary(P.walOpen(file)), { frames: 2, dbSize: 2, index: [[1, [1]], [2, [2]]] });
  const torn = copy(commits([[1], [2], [3]]));
  t.do('zerar a segunda metade da página no quadro 3', () => torn.write(Wal.offset(3) + FRAME_HEADER + 2048, new Uint8Array(2048)));
  t.expect('walOpen do quadro rasgado', () => summary(P.walOpen(torn)), { frames: 2, dbSize: 2, index: [[1, [1]], [2, [2]]] });
});

test('Um quadro ruim encerra o log, mesmo com bons depois', (t, P) => {
  const file = copy(commits([[1], [2], [3], [4]]));
  t.do('mudar um byte da página no quadro 2', () => file.write(Wal.offset(2) + FRAME_HEADER + 100, new Uint8Array([0xee])));
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});

test('Quadros trocados de lugar falham a soma corrente', (t, P) => {
  const file = copy(commits([[1], [2], [3]]));
  const two = file.read(Wal.offset(2), FRAME_SIZE);
  const three = file.read(Wal.offset(3), FRAME_SIZE);
  t.do('trocar os quadros 2 e 3, cada um inteiro', () => {
    file.write(Wal.offset(2), three);
    file.write(Wal.offset(3), two);
  });
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});

test('Quadros com sais velhos são de um log mais antigo', (t, P) => {
  const wal = commits([[1], [2], [3]]);
  t.do('recomeçar o log, como um checkpoint faz, e fazer commit da página 5', () => {
    wal.frames = 0;
    wal.index = new Map();
    wal.checksum = [0, 0];
    wal.checkpointSeq++;
    wal.salt1++;
    wal.salt2 = nextSalt();
    walAppend(wal, [{ page: 5, data: pageOf(50) }], 5);
  });
  t.expect('tamanho do arquivo: ainda 3 quadros', () => wal.file.size, 32 + 3 * 4120);
  const opened = () => P.walOpen(copy(wal));
  t.expect('walOpen', () => summary(opened()), { frames: 1, dbSize: 5, index: [[5, [1]]] });
  t.expect('número do checkpoint e sais', () => [opened().checkpointSeq, opened().salt1, opened().salt2], [wal.checkpointSeq, wal.salt1, wal.salt2]);
});

test('Um quadro com outros sais falha mesmo com a soma certa', (t, P) => {
  const wal = commits([[1], [2]]);
  const file = copy(wal);
  t.do('regravar o quadro 2 com o sal 1 mais um, e uma soma que segue o quadro 1', () => {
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

test('Um cabeçalho que não é de WAL quer dizer log vazio', (t, P) => {
  const written = new Wal();
  written.checkpointSeq = 9;
  walAppend(written, [{ page: 1, data: pageOf(1) }], 1);
  walAppend(written, [{ page: 2, data: pageOf(2) }], 2);
  // O que o walOpen achou: um cabeçalho recusado deixa o Wal como novo, com número do checkpoint 0.
  const rejected = (wal: Wal) => ({ frames: wal.frames, checkpointSeq: wal.checkpointSeq });
  // Uma palavra do cabeçalho trocada; a soma dele gravada de novo, a não ser que a palavra seja a soma.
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
  t.expect('walOpen do log como foi gravado: quadros', () => P.walOpen(copy(written)).frames, 2);
  t.expect('walOpen com magic 0x377f0684', () => rejected(P.walOpen(broken(0, 0x377f0684))), { frames: 0, checkpointSeq: 0 });
  t.expect('walOpen com versão 3007001', () => rejected(P.walOpen(broken(4, 3007001))), { frames: 0, checkpointSeq: 0 });
  t.expect('walOpen com tamanho de página 1024', () => rejected(P.walOpen(broken(8, 1024))), { frames: 0, checkpointSeq: 0 });
  t.expect('walOpen com a soma do cabeçalho errada', () => rejected(P.walOpen(broken(24, 12345))), { frames: 0, checkpointSeq: 0 });
  // O salt 2 é a última palavra: mudar só ele muda só a segunda metade da soma.
  const salted = () => {
    const file = copy(written);
    file.write(20, new Uint8Array([file.read(20, 1)[0] ^ 1]));
    return file;
  };
  t.expect('walOpen com um bit do salt 2 mudado', () => rejected(P.walOpen(salted())), { frames: 0, checkpointSeq: 0 });
  const alone = P.walOpen(WalFile.fromBytes(written.file.read(0, WAL_HEADER)));
  t.expect('walOpen só do cabeçalho: frames, salts e wal.checksum', () => [alone.frames, alone.salt1, alone.salt2, alone.checksum],
    [0, written.salt1, written.salt2, [getU32(written.file.read(24, 4), 0), getU32(written.file.read(28, 4), 0)]]);
});

// Um log em little-endian, como o sqlite3 grava num Mac: magic 0x377f0682 e somas que leem
// cada palavra com os bytes ao contrário. Os números em si continuam em big-endian.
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

test('Um log little-endian, como os que o sqlite3 grava num Mac', (t, P) => {
  let wal: Wal | null = null;
  t.do('wal = walOpen(file)', () => { wal = P.walOpen(littleEndian([[1, 2], [2]])); });
  t.expect('quadros, dbSize e índice', () => summary(wal!), { frames: 3, dbSize: 9, index: [[1, [1]], [2, [2, 3]]] });
  t.expect('wal.bigEndian', () => wal!.bigEndian, false);
  t.expect('número do checkpoint e sais', () => [wal!.checkpointSeq, wal!.salt1, wal!.salt2], [7, 0x0a0b0c0d, 0x01020304]);
});

test('walFind dá o quadro mais novo até um limite', (t, P) => {
  const wal = commits([[2], [3], [2], [4], [2]]);
  t.expect('walFind(wal, 2, 5)', () => P.walFind(wal, 2, 5), 5);
  t.expect('walFind(wal, 2, 4)', () => P.walFind(wal, 2, 4), 3);
  t.expect('walFind(wal, 2, 2)', () => P.walFind(wal, 2, 2), 1);
  t.expect('walFind(wal, 2, 0)', () => P.walFind(wal, 2, 0), 0);
  t.expect('walFind(wal, 4, 3)', () => P.walFind(wal, 4, 3), 0);
  t.expect('walFind(wal, 9, 5)', () => P.walFind(wal, 9, 5), 0);
});

// O quadro `k` de um log mudado por `edit`, com uma soma que continua a do quadro anterior.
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

test('Cada parte da conferência de um quadro conta', (t, P) => {
  const wal = commits([[1], [2], [3]]);
  const one = { frames: 1, dbSize: 1, index: [[1, [1]]] };
  t.expect('walOpen com outro sal 2 no quadro 2, e a soma certa',
    () => summary(P.walOpen(forged(wal, 2, frame => putU32(frame, 12, (wal.salt2 + 1) >>> 0)))), one);
  t.expect('walOpen com o número de página 0 no quadro 2, e a soma certa',
    () => summary(P.walOpen(forged(wal, 2, frame => putU32(frame, 0, 0)))), one);
  // Só a palavra gravada muda, então o quadro 3 ainda continua a soma dos bytes de antes.
  for (const [at, word] of [[16, 'primeira'], [20, 'segunda']] as [number, string][]) {
    const file = copy(wal);
    file.write(Wal.offset(2) + at, new Uint8Array([file.read(Wal.offset(2) + at, 1)[0] ^ 1]));
    t.expect(`walOpen com a ${word} palavra da soma do quadro 2 mudada`, () => summary(P.walOpen(file)), one);
  }
});

test('Um quadro que perdeu só zeros também está cortado', (t, P) => {
  const wal = commits([[1]]);
  t.do('confirmar a página 2, que é toda de zeros', () => walAppend(wal, [{ page: 2, data: pageOf(0) }], 2));
  const file = copy(wal);
  t.do('cortar os últimos 100 bytes do arquivo', () => file.truncate(file.size - 100));
  t.expect('walOpen', () => summary(P.walOpen(file)), { frames: 1, dbSize: 1, index: [[1, [1]]] });
});
