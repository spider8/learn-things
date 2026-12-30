// Testes do WAL. Todo log é um WalFile na memória, lido de volta byte a byte; as somas esperadas
// vêm de palavras pequenas calculadas à mão, e depois do walChecksum de referência.

function words(...values: number[]): Uint8Array {
  const bytes = new Uint8Array(values.length * 4);
  values.forEach((v, i) => putU32(bytes, i * 4, v));
  return bytes;
}

// Uma página de 4096 bytes, todo byte `fill`, para um quadro mostrar qual versão guarda.
function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

function u32(file: WalFile, offset: number): number {
  return getU32(file.read(offset, 4), 0);
}

// O cabeçalho de 24 bytes do quadro k: [página, commit, sal1, sal2, soma1, soma2].
function frameHeader(file: WalFile, k: number): number[] {
  const at = Wal.offset(k);
  return [0, 4, 8, 12, 16, 20].map(i => u32(file, at + i));
}

function frameFill(file: WalFile, k: number): number[] {
  const data = file.read(Wal.offset(k) + FRAME_HEADER, PAGE_SIZE);
  return [data[0], data[2048], data[4095]];
}

// O índice de um Wal como pares simples [página, quadros], na ordem das páginas.
function indexOf(wal: Wal): [number, number[]][] {
  return [...wal.index.entries()].sort((a, b) => a[0] - b[0]).map(([p, f]) => [p, [...f]]);
}

test('walChecksum soma as palavras duas a duas', (t, P) => {
  t.expect('walChecksum([1, 2], 0, 8, [0, 0], BE)', () => P.walChecksum(words(1, 2), 0, 8, [0, 0], true), [1, 3]);
  t.expect('walChecksum([1, 2, 3, 4], 0, 16, [0, 0], BE)', () => P.walChecksum(words(1, 2, 3, 4), 0, 16, [0, 0], true), [7, 14]);
  t.expect('walChecksum([1, 2], 0, 8, [1, 3], BE)', () => P.walChecksum(words(1, 2), 0, 8, [1, 3], true), [5, 10]);
  t.expect('walChecksum([9, 9, 1, 2], 8, 8, [0, 0], BE)', () => P.walChecksum(words(9, 9, 1, 2), 8, 8, [0, 0], true), [1, 3]);
  t.expect('walChecksum([1, 2, 3, 4], 0, 8, [0, 0], BE)', () => P.walChecksum(words(1, 2, 3, 4), 0, 8, [0, 0], true), [1, 3]);
  t.expect('walChecksum([9, 9, 1, 2].subarray(8), 0, 8, [0, 0], BE)', () => P.walChecksum(words(9, 9, 1, 2).subarray(8), 0, 8, [0, 0], true), [1, 3]);
});

test('Cada soma fica em 32 bits, e a ordem dos bytes é uma escolha', (t, P) => {
  t.expect('walChecksum([0xffffffff, 0xffffffff], 0, 8, [0, 0], BE)', () => P.walChecksum(words(0xffffffff, 0xffffffff), 0, 8, [0, 0], true), [0xffffffff, 0xfffffffe]);
  t.expect('walChecksum([0x80000000, 0], 0, 8, [0x80000000, 5], BE)', () => P.walChecksum(words(0x80000000, 0), 0, 8, [0x80000000, 5], true), [5, 10]);
  t.expect('walChecksum([1, 2], 0, 8, [0, 0], LE)', () => P.walChecksum(words(1, 2), 0, 8, [0, 0], false), [0x01000000, 0x03000000]);
  t.expect('walChecksum([0x01020304, 0], 0, 8, [0, 0], LE)', () => P.walChecksum(words(0x01020304, 0), 0, 8, [0, 0], false), [0x04030201, 0x04030201]);
});

test('O primeiro acréscimo grava o cabeçalho', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2], 5)', () => P.walAppend(wal, [{ page: 2, data: pageOf(7) }], 5));
  t.expect('tamanho do arquivo: 32 + 4120', () => wal.file.size, 32 + 4120);
  t.expect('magic, versão, tamanho da página, número do checkpoint', () => [0, 4, 8, 12].map(i => u32(wal.file, i)), [0x377f0683, 3007000, 4096, 0]);
  t.expect('sais em 16 e 20', () => [u32(wal.file, 16), u32(wal.file, 20)], [wal.salt1, wal.salt2]);
  t.expect('soma do cabeçalho em 24 e 28', () => [u32(wal.file, 24), u32(wal.file, 28)], walChecksum(wal.file.read(0, 24), 0, 24, [0, 0], true));
});

test('O cabeçalho guarda o número do checkpoint e os sais que o Wal tem', (t, P) => {
  const wal = new Wal();
  wal.checkpointSeq = 4;
  wal.salt1 = 0x11223344;
  wal.salt2 = 0xa0b0c0d0;
  t.do('walAppend(wal, [page 1], 1)', () => P.walAppend(wal, [{ page: 1, data: pageOf(1) }], 1));
  t.expect('bytes 12 a 23 do cabeçalho', () => [12, 16, 20].map(i => u32(wal.file, i)), [4, 0x11223344, 0xa0b0c0d0]);
  t.expect('sais do quadro 1', () => frameHeader(wal.file, 1).slice(2, 4), [0x11223344, 0xa0b0c0d0]);
});

test('Um quadro por página, e só o último é o commit', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 3, page 1, page 4], 4)', () => P.walAppend(wal, [{ page: 3, data: pageOf(30) }, { page: 1, data: pageOf(10) }, { page: 4, data: pageOf(40) }], 4));
  t.expect('tamanho do arquivo: 32 + 3 × 4120', () => wal.file.size, 32 + 3 * 4120);
  t.expect('página e commit dos quadros 1, 2, 3', () => [1, 2, 3].map(k => frameHeader(wal.file, k).slice(0, 2)), [[3, 0], [1, 0], [4, 4]]);
  t.expect('sais do quadro 3', () => frameHeader(wal.file, 3).slice(2, 4), [wal.salt1, wal.salt2]);
  t.expect('bytes 0, 2048 e 4095 dos dados de cada quadro', () => [1, 2, 3].map(k => frameFill(wal.file, k)), [[30, 30, 30], [10, 10, 10], [40, 40, 40]]);
});

test('Cada quadro continua a soma do anterior', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2, page 3], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(2) }, { page: 3, data: pageOf(3) }], 3));
  // O quadro k soma os seus 8 primeiros bytes e depois a página, a partir da soma do quadro k - 1.
  const expected = (k: number, previous: [number, number]): [number, number] => {
    const frame = wal.file.read(Wal.offset(k), FRAME_SIZE);
    return walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, previous, true), true);
  };
  const header: [number, number] = [u32(wal.file, 24), u32(wal.file, 28)];
  t.expect('tamanho do arquivo: 32 + 2 × 4120', () => wal.file.size, 32 + 2 * 4120);
  t.expect('soma do quadro 1', () => frameHeader(wal.file, 1).slice(4), expected(1, header));
  t.expect('soma do quadro 2', () => frameHeader(wal.file, 2).slice(4), expected(2, expected(1, header)));
  t.expect('wal.checksum', () => wal.checksum, frameHeader(wal.file, 2).slice(4));
  // Numa página toda igual, as duas ordens dos bytes dão a mesma soma.
  const data = pageOf(4);
  data.set([1, 2, 3, 4]);
  t.do('walAppend(wal, [página 4], 4), com bytes diferentes numa palavra', () => P.walAppend(wal, [{ page: 4, data }], 4));
  t.expect('soma do quadro 3, em big-endian', () => frameHeader(wal.file, 3).slice(4), expected(3, expected(2, expected(1, header))));
});

test('Um sync, depois de todas as gravações, e o Wal só muda depois dele', (t, P) => {
  const wal = new Wal();
  const seen: { writes: number; frames: number }[] = [];
  const sync = wal.file.sync.bind(wal.file);
  wal.file.sync = () => {
    seen.push({ writes: wal.file.writes, frames: wal.frames });
    sync();
  };
  t.do('walAppend(wal, [page 2, page 3, page 4], 4)', () => P.walAppend(wal, [2, 3, 4].map(page => ({ page, data: pageOf(page) })), 4));
  t.expect('syncs do log', () => seen.length, 1);
  t.expect('gravações antes do sync, de todas as gravações', () => seen.length ? seen[0].writes : -1, wal.file.writes);
  t.expect('wal.frames no momento do sync', () => seen.length ? seen[0].frames : -1, 0);
  t.expect('wal.frames depois do walAppend', () => wal.frames, 3);
});

test('Um segundo acréscimo vai depois do último quadro', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2, page 3], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(21) }, { page: 3, data: pageOf(31) }], 3));
  const header = wal.file.read(0, 32);
  t.do('walAppend(wal, [page 2, page 5], 5)', () => P.walAppend(wal, [{ page: 2, data: pageOf(22) }, { page: 5, data: pageOf(51) }], 5));
  t.expect('tamanho do arquivo: 32 + 4 × 4120', () => wal.file.size, 32 + 4 * 4120);
  t.expect('o cabeçalho não mudou', () => [...wal.file.read(0, 32)], [...header]);
  t.expect('página e commit dos quadros 3 e 4', () => [3, 4].map(k => frameHeader(wal.file, k).slice(0, 2)), [[2, 0], [5, 5]]);
  const frame3 = wal.file.read(Wal.offset(3), FRAME_SIZE);
  const previous: [number, number] = [frameHeader(wal.file, 2)[4], frameHeader(wal.file, 2)[5]];
  t.expect('soma do quadro 3, continuando o quadro 2', () => frameHeader(wal.file, 3).slice(4),
    walChecksum(frame3, FRAME_HEADER, PAGE_SIZE, walChecksum(frame3, 0, 8, previous, true), true));
});

test('Depois do commit o Wal conhece cada quadro de cada página', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [page 2, page 3], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(1) }, { page: 3, data: pageOf(1) }], 3));
  t.do('walAppend(wal, [page 2], 3)', () => P.walAppend(wal, [{ page: 2, data: pageOf(2) }], 3));
  t.do('walAppend(wal, [page 4, page 2], 4)', () => P.walAppend(wal, [{ page: 4, data: pageOf(3) }, { page: 2, data: pageOf(3) }], 4));
  t.expect('wal.frames', () => wal.frames, 5);
  t.expect('wal.dbSize', () => wal.dbSize, 4);
  t.expect('wal.index', () => indexOf(wal), [[2, [1, 3, 5]], [3, [2]], [4, [4]]]);
  t.expect('wal.checksum', () => wal.checksum, frameHeader(wal.file, 5).slice(4));
});

// Depois de um checkpoint completo o log recomeça: frames volta a 0 e os sais mudam, mas o arquivo
// guarda os bytes antigos.
test('O log recomeça com um cabeçalho novo, por cima do antigo', (t, P) => {
  const wal = new Wal();
  t.do('dois quadros, e o log recomeça com sais novos', () => {
    P.walAppend(wal, [{ page: 2, data: pageOf(21) }, { page: 3, data: pageOf(31) }], 3);
    wal.frames = 0;
    wal.index = new Map();
    wal.checksum = [0, 0];
    wal.checkpointSeq = 1;
    wal.salt1 = 0x11223344;
    wal.salt2 = 0xa0b0c0d0;
  });
  t.do('walAppend(wal, [page 4], 4)', () => P.walAppend(wal, [{ page: 4, data: pageOf(41) }], 4));
  t.expect('o arquivo não encolheu nem cresceu: 32 + 2 × 4120', () => wal.file.size, 32 + 2 * 4120);
  t.expect('número do checkpoint e sais no cabeçalho', () => [12, 16, 20].map(i => u32(wal.file, i)), [1, 0x11223344, 0xa0b0c0d0]);
  t.expect('soma do cabeçalho', () => [u32(wal.file, 24), u32(wal.file, 28)], walChecksum(wal.file.read(0, 24), 0, 24, [0, 0], true));
  t.expect('sais do quadro 1', () => frameHeader(wal.file, 1).slice(2, 4), [0x11223344, 0xa0b0c0d0]);
  t.expect('o que o walOpen de referência lê: quadros, dbSize e índice', () => {
    const r = walOpen(WalFile.fromBytes(wal.file.bytes()));
    return [r.frames, r.dbSize, indexOf(r)];
  }, [1, 4, [[4, [1]]]]);
});

// Um log de um quadro com as somas em little-endian, como o sqlite3 deixa num Mac, aberto pela
// recuperação de referência.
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

test('Um acréscimo num log little-endian continua little-endian', (t, P) => {
  const wal = littleEndianLog();
  t.expect('wal.bigEndian e wal.frames, do log aberto', () => [wal.bigEndian, wal.frames], [false, 1]);
  // Bytes diferentes numa mesma palavra: numa página toda igual, as duas ordens dão a mesma soma.
  const data = pageOf(31);
  data.set([1, 2, 3, 4]);
  t.do('walAppend(wal, [page 3], 3)', () => P.walAppend(wal, [{ page: 3, data }], 3));
  const frame = wal.file.read(Wal.offset(2), FRAME_SIZE);
  const previous: [number, number] = [frameHeader(wal.file, 1)[4], frameHeader(wal.file, 1)[5]];
  t.expect('soma do quadro 2, em little-endian', () => frameHeader(wal.file, 2).slice(4),
    walChecksum(frame, FRAME_HEADER, PAGE_SIZE, walChecksum(frame, 0, 8, previous, false), false));
  t.expect('o que o walOpen de referência lê de volta', () => {
    const r = walOpen(WalFile.fromBytes(wal.file.bytes()));
    return [r.frames, r.dbSize];
  }, [2, 3]);
  t.do('o log recomeça, e walAppend(wal, [page 2], 3)', () => {
    wal.frames = 0;
    wal.index = new Map();
    P.walAppend(wal, [{ page: 2, data: pageOf(22) }], 3);
  });
  t.expect('wal.bigEndian', () => wal.bigEndian, true);
  t.expect('o que o walOpen de referência lê de volta', () => {
    const r = walOpen(WalFile.fromBytes(wal.file.bytes()));
    return [r.bigEndian, r.frames, r.dbSize];
  }, [true, 1, 3]);
});

test('Nada para gravar não grava nada', (t, P) => {
  const wal = new Wal();
  t.do('walAppend(wal, [página 1], 1)', () => P.walAppend(wal, [{ page: 1, data: pageOf(1) }], 1));
  t.expect('tamanho do arquivo, com um quadro', () => wal.file.size, WAL_HEADER + FRAME_SIZE);
  const before = [wal.file.writes, wal.file.syncs];
  t.do('walAppend(wal, [], 1)', () => P.walAppend(wal, [], 1));
  t.expect('tamanho do arquivo', () => wal.file.size, WAL_HEADER + FRAME_SIZE);
  t.expect('gravações e syncs', () => [wal.file.writes, wal.file.syncs], before);
  t.expect('wal.frames', () => wal.frames, 1);
  const fresh = new Wal();
  t.do('walAppend(fresh, [], 1), num log ainda sem cabeçalho', () => P.walAppend(fresh, [], 1));
  t.expect('tamanho do arquivo, gravações e syncs', () => [fresh.file.size, fresh.file.writes, fresh.file.syncs], [0, 0, 0]);
  t.do('walAppend(wal, [], 9)', () => P.walAppend(wal, [], 9));
  t.expect('wal.dbSize: ainda o do último commit', () => wal.dbSize, 1);
});

test('O que o walAppend grava, o walOpen de referência lê de volta', (t, P) => {
  const wal = new Wal();
  t.do('três commits de 2, 1 e 3 páginas', () => {
    P.walAppend(wal, [{ page: 1, data: pageOf(1) }, { page: 2, data: pageOf(2) }], 2);
    P.walAppend(wal, [{ page: 3, data: pageOf(3) }], 3);
    P.walAppend(wal, [{ page: 2, data: pageOf(4) }, { page: 4, data: pageOf(5) }, { page: 1, data: pageOf(6) }], 4);
  });
  const read = () => walOpen(WalFile.fromBytes(wal.file.bytes()));
  t.expect('quadros, dbSize e sais, lidos de volta', () => {
    const r = read();
    return [r.frames, r.dbSize, r.salt1, r.salt2];
  }, [6, 4, wal.salt1, wal.salt2]);
  t.expect('índice, lido de volta', () => indexOf(read()), [[1, [1, 6]], [2, [2, 4]], [3, [3]], [4, [5]]]);
});
