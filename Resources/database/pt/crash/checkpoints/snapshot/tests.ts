// Testes de snapshot. Duas ou três conexões dividem um Wal; os commits são gravados pelo
// walAppend de referência, e o que um leitor vê é o quadro que o walFind dá para a marca dele.

function pageOf(fill: number): Uint8Array {
  return new Uint8Array(PAGE_SIZE).fill(fill);
}

function commit(wal: Wal, page: number, fill: number): void {
  walAppend(wal, [{ page, data: pageOf(fill) }], Math.max(page, wal.dbSize));
}

// O byte de `page` como um leitor com este snapshot o vê, ou 0 quando ele não está no log.
function seen(wal: Wal, snapshot: Snapshot, page: number): number {
  const frame = walFind(wal, page, snapshot.mark);
  return frame === 0 ? 0 : wal.frameData(frame)[0];
}

// O nome e a mensagem do erro que uma ação lança, ou null.
function failure(action: () => unknown): string | null {
  try {
    action();
    return null;
  } catch (e: any) {
    if (__tests.isMistake(e)) throw e;
    return e instanceof BusyError ? `BusyError: ${e.message}` : String(e?.message ?? e);
  }
}

test('beginRead fica com o último commit como marca', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  commit(wal, 3, 30);
  let a: Snapshot | null = null;
  t.do('a = beginRead(wal)', () => { a = P.beginRead(wal); });
  t.expect('a.mark', () => a!.mark, 2);
  t.expect('wal.readers tem a', () => wal.readers.length === 1 && wal.readers[0] === a, true);
  let b: Snapshot | null = null;
  t.do('b = beginRead(wal)', () => { b = P.beginRead(wal); });
  t.expect('dois leitores, dois objetos diferentes', () => wal.readers.length === 2 && a !== b, true);
});

test('Um leitor continua vendo o banco como estava', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  let reader: Snapshot | null = null;
  t.do('reader = beginRead(wal)', () => { reader = P.beginRead(wal); });
  t.do('outra conexão faz commit da página 2 cheia de 21, depois da 3 com 31', () => {
    commit(wal, 2, 21);
    commit(wal, 3, 31);
  });
  t.expect('página 2 como o leitor a vê', () => seen(wal, reader!, 2), 20);
  t.expect('página 3 como o leitor a vê: do arquivo do banco', () => seen(wal, reader!, 3), 0);
  t.expect('página 2 para um leitor que começa agora', () => seen(wal, P.beginRead(wal), 2), 21);
});

test('endRead tira esse leitor e nenhum outro', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  const a = P.beginRead(wal);
  const b = P.beginRead(wal);
  const c = P.beginRead(wal);
  t.do('endRead(wal, b)', () => P.endRead(wal, b));
  t.expect('wal.readers é a e c', () => wal.readers.length === 2 && wal.readers[0] === a && wal.readers[1] === c, true);
  t.do('endRead(wal, b) de novo', () => P.endRead(wal, b));
  t.expect('leitores que sobraram', () => wal.readers.length, 2);
  t.do('endRead(wal, { mark: 1 })', () => P.endRead(wal, { mark: 1 }));
  t.expect('leitores que sobraram: uma cópia não é o leitor', () => wal.readers.length, 2);
});

test('Só uma conexão escreve por vez', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  const a = P.beginRead(wal);
  const b = P.beginRead(wal);
  t.expect('beginWrite(wal, a)', () => failure(() => P.beginWrite(wal, a)), null);
  t.expect('wal.writer é a', () => wal.writer === a, true);
  t.expect('beginWrite(wal, b)', () => failure(() => P.beginWrite(wal, b)), 'BusyError: database is locked');
  t.expect('wal.writer continua a', () => wal.writer === a, true);
  t.expect('beginWrite(wal, a) de novo', () => failure(() => P.beginWrite(wal, a)), null);
});

test('endWrite deixa o próximo escritor entrar', (t, P) => {
  const wal = new Wal();
  const a = P.beginRead(wal);
  const b = P.beginRead(wal);
  t.do('beginWrite(wal, a)', () => P.beginWrite(wal, a));
  t.do('endWrite(wal, b)', () => P.endWrite(wal, b));
  t.expect('wal.writer: b não era o escritor, nada muda', () => wal.writer === a, true);
  t.do('endWrite(wal, a)', () => P.endWrite(wal, a));
  t.expect('wal.writer', () => wal.writer, null);
  t.expect('beginWrite(wal, b)', () => failure(() => P.beginWrite(wal, b)), null);
  t.expect('wal.readers: a parou de escrever, e continua lendo', () => [wal.readers.length, wal.readers.includes(a), wal.readers.includes(b)], [2, true, true]);
});

test('Um escritor precisa partir do commit mais novo', (t, P) => {
  const wal = new Wal();
  commit(wal, 2, 20);
  const old = P.beginRead(wal);
  t.do('outra conexão faz commit da página 3', () => commit(wal, 3, 30));
  t.expect('beginWrite(wal, old)', () => failure(() => P.beginWrite(wal, old)), 'BusyError: database is locked');
  t.expect('wal.writer', () => wal.writer, null);
  const fresh = P.beginRead(wal);
  t.expect('beginWrite(wal, fresh)', () => failure(() => P.beginWrite(wal, fresh)), null);
});

test('Um checkpoint para no leitor mais antigo', (t, P) => {
  const wal = new Wal();
  t.expect('checkpointLimit de um log vazio', () => P.checkpointLimit(wal), 0);
  commit(wal, 2, 20);
  commit(wal, 2, 21);
  t.expect('checkpointLimit sem leitores', () => P.checkpointLimit(wal), 2);
  const a = P.beginRead(wal);
  commit(wal, 2, 22);
  const b = P.beginRead(wal);
  commit(wal, 3, 30);
  t.expect('checkpointLimit com leitores em 2 e 3', () => P.checkpointLimit(wal), 2);
  t.do('endRead(wal, a)', () => P.endRead(wal, a));
  t.expect('checkpointLimit com um leitor em 3', () => P.checkpointLimit(wal), 3);
  t.do('endRead(wal, b)', () => P.endRead(wal, b));
  t.expect('checkpointLimit sem leitores', () => P.checkpointLimit(wal), 4);
});

test('A menor marca é pelo número, e pode ser 0', (t, P) => {
  const wal = new Wal();
  const early = P.beginRead(wal);
  commit(wal, 2, 20);
  commit(wal, 2, 21);
  t.expect('checkpointLimit com um leitor que começou com o log vazio', () => P.checkpointLimit(wal), 0);
  P.beginRead(wal);
  t.do('endRead(wal, early)', () => P.endRead(wal, early));
  t.do('faz commits até o quadro 10', () => { for (let f = 3; f <= 10; f++) commit(wal, 3, f); });
  P.beginRead(wal);
  commit(wal, 3, 11);
  t.expect('checkpointLimit com leitores em 2 e 10', () => P.checkpointLimit(wal), 2);
});

test('Um checkpoint até o limite nunca tira uma página de baixo de um leitor', (t, P) => {
  const disk = new Disk();
  for (let n = 1; n <= 3; n++) disk.write(n, pageOf(n));
  const wal = new Wal();
  commit(wal, 2, 20);
  const reader = P.beginRead(wal);
  commit(wal, 2, 21);
  t.do('walCheckpoint(wal, disk, checkpointLimit(wal))', () => walCheckpoint(wal, disk, P.checkpointLimit(wal)));
  t.expect('página 2 no arquivo do banco', () => disk.peek(2)[0], 20);
  t.expect('página 2 como o leitor a vê', () => seen(wal, reader, 2), 20);
  t.expect('quadros no log', () => wal.frames, 2);
  t.do('endRead(wal, reader), depois walCheckpoint(wal, disk, checkpointLimit(wal))', () => {
    P.endRead(wal, reader);
    walCheckpoint(wal, disk, P.checkpointLimit(wal));
  });
  t.expect('página 2 no arquivo do banco', () => disk.peek(2)[0], 21);
  t.expect('quadros no log: ele recomeçou', () => wal.frames, 0);
});
