// Testes do índice compartilhado. Cada teste monta um -shm na memória com ShmFile; attach('A') e
// attach('B') são dois processos que veem os mesmos bytes e seguram as próprias travas.

// O número da página guardado para o quadro na `position` de um bloco, e o valor na vaga `slot` do hash.
function listAt(bytes: Uint8Array, block: number, position: number): number {
  return getU32LE(bytes, (block === 0 ? SHM_HEADER : 0) + 4 * (position - 1));
}

function slotAt(bytes: Uint8Array, slot: number): number {
  return getU16LE(bytes, SHM_HASH + 2 * slot);
}

function markOf(shm: Shm, i: number): number {
  return getU32LE(shm.block(0), ShmInfo.READ_MARK + 4 * i);
}

// Um -shm como o leitor o encontra: o cabeçalho gravado pela referência, o backfill e as marcas.
function prepared(frames: number, backfill: number, marks: number[]): ShmFile {
  const file = new ShmFile();
  const shm = file.attach('setup');
  shmWriteHeader(shm, { change: 1, bigEndian: true, frames, pages: 3, checksum: [1, 2], salt1: 10, salt2: 20 });
  putU32LE(shm.block(0), ShmInfo.BACKFILL, backfill);
  marks.forEach((m, i) => putU32LE(shm.block(0), ShmInfo.READ_MARK + 4 * i, m));
  return file;
}

const NONE = SHM_NOT_USED;

const SAMPLE: WalIndexHeader = { change: 7, bigEndian: true, frames: 12, pages: 5, checksum: [1, 2], salt1: 0x11223344, salt2: 0x55667788 };

// Os bytes 0 a 47 de um -shm que o /usr/bin/sqlite3 gravou depois de dois commits.
const FROM_SQLITE = [
  0x18, 0xe2, 0x2d, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x10,
  0x04, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x0c, 0x58, 0x7a, 0x98, 0xe3, 0xa3, 0xa8, 0xf4,
  0x2e, 0x58, 0x1d, 0x37, 0xf7, 0xf7, 0x74, 0x6e, 0xa2, 0xb3, 0xd2, 0xe2, 0xad, 0x33, 0x2e, 0x32,
];

test('shmAppend guarda a página e uma vaga do hash que aponta para ela', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 1, 2)', () => P.shmAppend(shm, 1, 2));
  t.expect('página do quadro 1, no byte 136 do bloco 0', () => listAt(shm.block(0), 0, 1), 2);
  t.expect('vaga do hash (2 × 383) & 8191 = 766', () => slotAt(shm.block(0), 766), 1);
  t.do('shmAppend(shm, 2, 7)', () => P.shmAppend(shm, 2, 7));
  t.expect('página do quadro 2, no byte 140', () => listAt(shm.block(0), 0, 2), 7);
  t.expect('vaga do hash (7 × 383) & 8191 = 2681', () => slotAt(shm.block(0), 2681), 2);
});

test('Uma vaga ocupada passa para a seguinte', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 1, 5): vaga (5 × 383) & 8191 = 1915', () => P.shmAppend(shm, 1, 5));
  t.do('shmAppend(shm, 2, 8197): 8197 × 383 cai em 1915 também', () => P.shmAppend(shm, 2, 8197));
  t.do('shmAppend(shm, 3, 5): a página 5 de novo', () => P.shmAppend(shm, 3, 5));
  t.expect('vagas 1915, 1916 e 1917', () => [1915, 1916, 1917].map(s => slotAt(shm.block(0), s)), [1, 2, 3]);
  t.expect('a vaga 1918 continua vazia', () => slotAt(shm.block(0), 1918), 0);
});

test('O quadro 4063 começa o bloco 1', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 4062, 7): o último quadro do bloco 0', () => P.shmAppend(shm, 4062, 7));
  t.expect('a página dele, no byte 136 + 4 × 4061 = 16380', () => getU32LE(shm.block(0), 16380), 7);
  t.do('shmAppend(shm, 4063, 9)', () => P.shmAppend(shm, 4063, 9));
  t.expect('a página dele, no byte 0 do bloco 1', () => listAt(shm.block(1), 1, 1), 9);
  t.expect('a vaga (9 × 383) & 8191 = 3447 do bloco 1 guarda a posição 1', () => slotAt(shm.block(1), 3447), 1);
  t.expect('o bloco 0 não tem vaga para a página 9', () => slotAt(shm.block(0), 3447), 0);
  t.do('shmAppend(shm, 8158, 4): o último quadro do bloco 1', () => P.shmAppend(shm, 8158, 4));
  t.expect('a página dele, no byte 4 × 4095 do bloco 1', () => listAt(shm.block(1), 1, 4096), 4);
});

test('O primeiro quadro de um bloco apaga o que um log mais velho deixou ali', (t, P) => {
  const shm = new ShmFile().attach('A');
  shmWriteHeader(shm, SAMPLE);
  for (const [frame, page] of [[1, 2], [2, 3], [3, 2]]) shmAppend(shm, frame, page);
  t.do('um log velho deixou os quadros 1 a 3; o log novo começa: shmAppend(shm, 1, 4)', () => P.shmAppend(shm, 1, 4));
  t.expect('as páginas dos quadros 1, 2 e 3', () => [1, 2, 3].map(p => listAt(shm.block(0), 0, p)), [4, 0, 0]);
  t.expect('as vagas da página 2 (766, 767) e da página 3 (1149)', () => [766, 767, 1149].map(s => slotAt(shm.block(0), s)), [0, 0, 0]);
  t.expect('a vaga da página 4 (1532)', () => slotAt(shm.block(0), 1532), 1);
  t.expect('o cabeçalho no começo do bloco 0 fica intacto', () => shmReadHeader(shm), SAMPLE);
});

test('shmFind dá o quadro mais novo de min a max', (t, P) => {
  const shm = new ShmFile().attach('A');
  for (const [frame, page] of [[1, 2], [2, 3], [3, 2], [4, 2], [5, 8194]]) shmAppend(shm, frame, page);
  t.expect('shmFind(shm, 2, 1, 5)', () => P.shmFind(shm, 2, 1, 5), 4);
  t.expect('shmFind(shm, 2, 1, 3)', () => P.shmFind(shm, 2, 1, 3), 3);
  t.expect('shmFind(shm, 2, 1, 2)', () => P.shmFind(shm, 2, 1, 2), 1);
  t.expect('shmFind(shm, 3, 1, 5)', () => P.shmFind(shm, 3, 1, 5), 2);
  t.expect('shmFind(shm, 8194, 1, 5): divide a vaga 766 com a página 2', () => P.shmFind(shm, 8194, 1, 5), 5);
  t.expect('shmFind(shm, 9, 1, 5): não está no log', () => P.shmFind(shm, 9, 1, 5), 0);
  t.expect('shmFind(shm, 2, 2, 2): o quadro 2 guarda a página 3', () => P.shmFind(shm, 2, 2, 2), 0);
  t.expect('shmFind(shm, 2, 5, 5)', () => P.shmFind(shm, 2, 5, 5), 0);
  t.expect('shmFind(shm, 2, 4, 4)', () => P.shmFind(shm, 2, 4, 4), 4);
  t.expect('shmFind(shm, 3, 3, 5): o quadro 2 já foi copiado', () => P.shmFind(shm, 3, 3, 5), 0);
});

test('shmFind olha primeiro o bloco mais novo', (t, P) => {
  const shm = new ShmFile().attach('A');
  for (const [frame, page] of [[1, 2], [2, 3], [4063, 2], [4064, 6]]) shmAppend(shm, frame, page);
  t.expect('shmFind(shm, 2, 1, 4064)', () => P.shmFind(shm, 2, 1, 4064), 4063);
  t.expect('shmFind(shm, 2, 1, 4062)', () => P.shmFind(shm, 2, 1, 4062), 1);
  t.expect('shmFind(shm, 3, 1, 4064): só no bloco 0', () => P.shmFind(shm, 3, 1, 4064), 2);
  t.expect('shmFind(shm, 6, 1, 4064)', () => P.shmFind(shm, 6, 1, 4064), 4064);
  t.expect('shmFind(shm, 2, 4064, 4064)', () => P.shmFind(shm, 2, 4064, 4064), 0);
  t.expect('shmFind(shm, 3, 4063, 4064): o bloco 0 fica antes de min', () => P.shmFind(shm, 3, 4063, 4064), 0);
});

test('shmWriteHeader grava os mesmos 48 bytes duas vezes', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmWriteHeader(shm, { change: 7, bigEndian: true, frames: 12, pages: 5, checksum: [1, 2], salt1: 0x11223344, salt2: 0x55667788 })',
    () => P.shmWriteHeader(shm, SAMPLE));
  const b = shm.block(0);
  t.expect('versão, mudança, gravado, big-endian, tamanho da página', () => [getU32LE(b, 0), getU32LE(b, 8), b[12], b[13], getU16LE(b, 14)], [3007000, 7, 1, 1, 4096]);
  t.expect('quadros, páginas e a soma, em little-endian', () => [getU32LE(b, 16), getU32LE(b, 20), getU32LE(b, 24), getU32LE(b, 28)], [12, 5, 1, 2]);
  t.expect('bytes 32 a 39: os sais como no -wal', () => [...b.slice(32, 40)], [0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88]);
  const sum = walChecksum(b, 0, 40, [0, 0], false);
  t.expect('bytes 40 a 47: a soma dos bytes 0 a 39', () => [getU32LE(b, 40), getU32LE(b, 44)], sum);
  t.expect('a cópia 2 (bytes 48 a 95) é igual à cópia 1', () => b.slice(48, 96).join() === b.slice(0, 48).join(), true);
  t.do('shmWriteHeader de novo, com bigEndian: false', () => P.shmWriteHeader(shm, { ...SAMPLE, bigEndian: false }));
  t.expect('byte 13', () => b[13], 0);
});

test('A segunda cópia entra primeiro', (t, P) => {
  const order: number[] = [];
  class Watched extends Uint8Array {
    set(source: ArrayLike<number>, at?: number): void {
      order.push(at ?? 0);
      super.set(source, at);
    }
  }
  const block = new Watched(SHM_BLOCK);
  const shm: Shm = { block: () => block, locks: new ShmFile().attach('A').locks };
  t.do('shmWriteHeader(shm, header)', () => P.shmWriteHeader(shm, SAMPLE));
  t.expect('onde cada cópia foi posta no bloco 0, em ordem', () => order, [48, 0]);
});

test('A cópia 1 não muda antes de a cópia 2 estar inteira', (t, P) => {
  const seen: number[][] = [];
  class Watched extends Uint8Array {
    set(source: ArrayLike<number>, at?: number): void {
      seen.push([at ?? 0, getU32LE(this, 16), getU32LE(this, 64)]);
      super.set(source, at);
    }
  }
  const block = new Watched(SHM_BLOCK);
  const shm: Shm = { block: () => block, locks: new ShmFile().attach('A').locks };
  t.do('shmWriteHeader(shm, cabeçalho) com frames: 12', () => P.shmWriteHeader(shm, SAMPLE));
  seen.length = 0;
  t.do('shmWriteHeader(shm, cabeçalho) com frames: 15', () => P.shmWriteHeader(shm, { ...SAMPLE, change: 8, frames: 15 }));
  t.expect('a cada set: [onde, frames na cópia 1, frames na cópia 2]', () => seen, [[48, 12, 12], [0, 12, 15]]);
});

test('shmReadHeader lê o que foi gravado, e um que o sqlite3 gravou', (t, P) => {
  const shm = new ShmFile().attach('A');
  shmWriteHeader(shm, SAMPLE);
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm), SAMPLE);
  t.do('pôr no bloco 0 os 96 bytes de um -shm do /usr/bin/sqlite3', () => {
    shm.block(0).set(FROM_SQLITE, 0);
    shm.block(0).set(FROM_SQLITE, 48);
  });
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm),
    { change: 3, bigEndian: false, frames: 4, pages: 2, checksum: [0x987a580c, 0xf4a8a3e3], salt1: 0x2e581d37, salt2: 0xf7f7746e });
});

test('Um cabeçalho no meio da gravação, ou nunca gravado, é lido como null', (t, P) => {
  const shm = new ShmFile().attach('A');
  shmWriteHeader(shm, SAMPLE);
  t.expect('um cabeçalho inteiro', () => P.shmReadHeader(shm) !== null, true);
  t.do('um escritor parou entre as cópias: a cópia 2 diz 13 quadros, a cópia 1 ainda 12', () => putU32LE(shm.block(0), 48 + 16, 13));
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm), null);
  t.do('as duas cópias dizem 13 quadros, com a soma velha', () => putU32LE(shm.block(0), 16, 13));
  t.expect('shmReadHeader(shm)', () => P.shmReadHeader(shm), null);
  t.expect('shmReadHeader de um -shm que ninguém gravou', () => P.shmReadHeader(new ShmFile().attach('A')), null);
  for (const at of [40, 44]) {
    const sum = new ShmFile().attach('A');
    shmWriteHeader(sum, SAMPLE);
    for (const copy of [0, 48]) sum.block(0)[copy + at] ^= 1;
    t.expect(`shmReadHeader com o byte ${at} mudado nas duas cópias`, () => P.shmReadHeader(sum), null);
  }
  for (const at of [48, 95]) {
    const half = new ShmFile().attach('A');
    shmWriteHeader(half, SAMPLE);
    half.block(0)[at] ^= 1;
    t.expect(`shmReadHeader com o byte ${at} mudado, na cópia 2`, () => P.shmReadHeader(half), null);
  }
});

test('Com tudo copiado, o leitor pega a marca 0', (t, P) => {
  const file = prepared(6, 6, [0, 6, NONE, NONE, NONE]);
  const a = file.attach('A');
  t.expect('shmBeginRead(a, 6)', () => P.shmBeginRead(a, 6), 0);
  t.expect('quem segura READ 0', () => file.held(WAL_READ_LOCK(0)), ['A']);
  t.expect('nada mais está seguro', () => [1, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).length), [0, 0, 0, 0]);
  t.expect('shmBeginRead(b, 6) com backfill em 8, além dos quadros dele: o arquivo tem páginas que ele não pode ver',
    () => P.shmBeginRead(prepared(8, 8, [0, 6, NONE, NONE, NONE]).attach('B'), 6), 1);
});

test('O leitor sobe uma marca livre até os quadros dele', (t, P) => {
  const file = prepared(5, 2, [0, NONE, NONE, NONE, NONE]);
  const a = file.attach('A');
  t.expect('shmBeginRead(a, 5)', () => P.shmBeginRead(a, 5), 1);
  t.expect('marca 1', () => markOf(a, 1), 5);
  t.expect('quem segura READ 1', () => file.held(WAL_READ_LOCK(1)), ['A']);
  t.expect('READ 0 e as outras marcas estão livres', () => [0, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).length), [0, 0, 0, 0]);
});

test('Leitores no mesmo quadro dividem uma marca', (t, P) => {
  const file = prepared(5, 2, [0, NONE, NONE, NONE, NONE]);
  const a = file.attach('A');
  const b = file.attach('B');
  t.expect('shmBeginRead(a, 5)', () => P.shmBeginRead(a, 5), 1);
  t.expect('shmBeginRead(b, 5)', () => P.shmBeginRead(b, 5), 1);
  t.expect('quem segura READ 1', () => file.held(WAL_READ_LOCK(1)), ['A', 'B']);
  t.expect('as marcas 2 a 4 continuam sem uso', () => [2, 3, 4].map(i => markOf(a, i)), [NONE, NONE, NONE]);
});

test('Uma marca com que alguém lê não se move', (t, P) => {
  const file = prepared(5, 2, [0, NONE, NONE, NONE, NONE]);
  const a = file.attach('A');
  const b = file.attach('B');
  t.expect('shmBeginRead(a, 5)', () => P.shmBeginRead(a, 5), 1);
  t.do('outro processo faz o commit dos quadros 6 a 8', () => {
    shmWriteHeader(a, { change: 2, bigEndian: true, frames: 8, pages: 3, checksum: [1, 2], salt1: 10, salt2: 20 });
  });
  t.expect('shmBeginRead(b, 8)', () => P.shmBeginRead(b, 8), 2);
  t.expect('marcas 1 e 2', () => [markOf(a, 1), markOf(a, 2)], [5, 8]);
  t.expect('quem segura READ 1 e READ 2', () => [file.held(WAL_READ_LOCK(1)), file.held(WAL_READ_LOCK(2))], [['A'], ['B']]);
});

test('Com todas as marcas seguras, o leitor divide a maior que pode usar', (t, P) => {
  const file = prepared(9, 2, [0, 5, 6, 8, 12]);
  for (const [owner, i] of [['C', 1], ['D', 2], ['E', 3], ['F', 4]] as [string, number][]) file.attach(owner).locks.shared(WAL_READ_LOCK(i));
  const a = file.attach('A');
  t.expect('shmBeginRead(a, 9): a marca 4 é 12, além do log', () => P.shmBeginRead(a, 9), 3);
  t.expect('as marcas 1 a 4 não mudaram', () => [1, 2, 3, 4].map(i => markOf(a, i)), [5, 6, 8, 12]);
  t.expect('quem segura READ 3', () => file.held(WAL_READ_LOCK(3)), ['A', 'E']);
  const uneven = prepared(9, 2, [0, 8, 5, NONE, NONE]);
  const busy = uneven.attach('B');
  for (let i = 1; i <= 4; i++) busy.locks.shared(WAL_READ_LOCK(i));
  t.expect('shmBeginRead(c, 9): as marcas 1 a 4 são 8, 5, sem uso e sem uso', () => P.shmBeginRead(uneven.attach('C'), 9), 1);
  const past = prepared(9, 2, [0, 12, 13, 14, NONE]);
  const newer = past.attach('B');
  for (let i = 1; i <= 4; i++) newer.locks.shared(WAL_READ_LOCK(i));
  t.expect('shmBeginRead(d, 9): todas as marcas estão seguras e além do log', () => P.shmBeginRead(past.attach('D'), 9), -1);
});

test('A marca 4 vale como as outras', (t, P) => {
  const file = prepared(9, 2, [0, 5, 6, 8, 9]);
  for (let i = 1; i <= 4; i++) file.attach('B').locks.shared(WAL_READ_LOCK(i));
  t.expect('shmBeginRead(a, 9): as marcas 1 a 4 estão presas em 5, 6, 8 e 9', () => P.shmBeginRead(file.attach('A'), 9), 4);
  const last = prepared(9, 2, [0, 5, 6, 8, NONE]);
  for (let i = 1; i <= 3; i++) last.attach('B').locks.shared(WAL_READ_LOCK(i));
  const a = last.attach('A');
  t.expect('shmBeginRead(a, 9): as marcas 1 a 3 estão presas, e só a marca 4 pode andar', () => P.shmBeginRead(a, 9), 4);
  t.expect('a marca 4', () => markOf(a, 4), 9);
});

test('Uma marca travada sozinha por outro quer dizer tentar de novo', (t, P) => {
  const file = prepared(6, 6, [0, 6, NONE, NONE, NONE]);
  const a = file.attach('A');
  const checkpointer = file.attach('B');
  t.expect('shmBeginRead(a, 6)', () => P.shmBeginRead(a, 6), 0);
  a.locks.unlock(WAL_READ_LOCK(0));
  t.do('B trava READ 0 sozinho, como faz um checkpoint copiando para o arquivo', () => checkpointer.locks.exclusive(WAL_READ_LOCK(0)));
  t.expect('shmBeginRead(a, 6)', () => P.shmBeginRead(a, 6), -1);
  t.do('B solta READ 0 e trava READ 1 a READ 4 sozinho', () => {
    checkpointer.locks.unlock(WAL_READ_LOCK(0));
    for (let i = 1; i <= 4; i++) checkpointer.locks.exclusive(WAL_READ_LOCK(i));
  });
  t.expect('shmBeginRead(a, 9)', () => P.shmBeginRead(a, 9), -1);
  t.expect('A não segura nada depois de desistir', () => [0, 1, 2, 3, 4].map(i => file.held(WAL_READ_LOCK(i)).includes('A')), [false, false, false, false, false]);
});

test('Depois da última vaga vem a primeira', (t, P) => {
  const shm = new ShmFile().attach('A');
  t.do('shmAppend(shm, 1, 385): vaga (385 × 383) & 8191 = 8191', () => P.shmAppend(shm, 1, 385));
  t.do('shmAppend(shm, 2, 385): a 8191 está ocupada', () => P.shmAppend(shm, 2, 385));
  t.expect('vagas 8191, 0 e 1', () => [8191, 0, 1].map(s => slotAt(shm.block(0), s)), [1, 2, 0]);
  t.expect('shmFind(shm, 385, 1, 2)', () => P.shmFind(shm, 385, 1, 2), 2);
});

test('Uma marca que mudou antes da trava quer dizer tentar de novo', (t, P) => {
  t.expect('shmBeginRead(a, 5) sem ninguém no caminho', () => P.shmBeginRead(prepared(5, 2, [0, 5, NONE, NONE, NONE]).attach('A'), 5), 1);
  const file = prepared(5, 2, [0, 5, NONE, NONE, NONE]);
  const a = file.attach('A');
  // Outro processo entra no pior momento: logo antes de a trava dividida de A ser dada.
  const raced: Shm = {
    block: i => a.block(i),
    locks: {
      shared: lock => {
        if (lock === WAL_READ_LOCK(1)) putU32LE(a.block(0), ShmInfo.READ_MARK + 4, 9);
        return a.locks.shared(lock);
      },
      exclusive: lock => a.locks.exclusive(lock),
      unlock: lock => a.locks.unlock(lock),
    },
  };
  t.expect('shmBeginRead(a, 5), enquanto outro processo leva a marca 1 de 5 para 9', () => P.shmBeginRead(raced, 5), -1);
  t.expect('quem segura READ 1', () => file.held(WAL_READ_LOCK(1)), []);
});
