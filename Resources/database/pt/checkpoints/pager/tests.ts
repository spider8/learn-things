// Testes do pager. O disco conta as leituras e gravações, e um LogDisk também lembra quais
// páginas foram gravadas, em ordem. Os campos do cabeçalho são lidos direto dos bytes da página 1.

class LogDisk extends Disk {
  log: number[] = [];

  write(n: number, data: Uint8Array): void {
    this.log.push(n);
    super.write(n, data);
  }
}

// Um arquivo com `pages` páginas: a 1 de newFirstPage, as outras com o próprio número no byte 0.
function file(pages: number): LogDisk {
  const disk = new LogDisk();
  disk.write(1, newFirstPage());
  for (let n = 2; n <= pages; n++) {
    const data = new Uint8Array(PAGE_SIZE);
    data[0] = n;
    disk.write(n, data);
  }
  disk.log = [];
  disk.reads = 0;
  disk.writes = 0;
  return disk;
}

function throws(action: () => unknown): boolean {
  try {
    action();
    return false;
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return true;
  }
}

// A lista de livres, lida dos bytes da página 1 e de cada tronco: [tronco, [folhas]] por tronco.
function freeList(pager: Pager): { count: number; trunks: [number, number[]][] } {
  const header = pager.page(1).data;
  const trunks: [number, number[]][] = [];
  for (let n = getU32(header, Header.FIRST_FREELIST_TRUNK); n !== 0 && trunks.length < 50; ) {
    const data = pager.page(n).data;
    const leaves: number[] = [];
    const count = getU32(data, 4);
    for (let i = 0; i < Math.min(count, 1100); i++) leaves.push(getU32(data, 8 + 4 * i));
    trunks.push([n, leaves.length > 6 ? [...leaves.slice(0, 3), -1, ...leaves.slice(-2)] : leaves]);
    n = getU32(data, 0);
  }
  return { count: getU32(header, Header.FREELIST_COUNT), trunks };
}

test('Um arquivo novo ganha a página 1; um antigo fica como está', (t, P) => {
  const disk = new LogDisk();
  let pager!: Pager;
  t.do('pager = new Pager(new Disk(), 4)', () => { pager = new P.Pager(disk, 4); });
  t.expect('disk.pageCount()', () => disk.pageCount(), 1);
  t.expect('páginas gravadas', () => disk.log, [1]);
  t.expect('pageCount', () => pager.pageCount, 1);
  t.expect('os primeiros 15 bytes', () => utf8Decode(pager.page(1).data.slice(0, 15)), 'SQLite format 3');
  const old = file(3);
  t.do('pager = new Pager(disco com 3 páginas, 4)', () => { pager = new P.Pager(old, 4); });
  t.expect('pageCount', () => pager.pageCount, 3);
  t.expect('disk.writes', () => old.writes, 0);
  t.expect('page(3).data[0]', () => pager.page(3).data[0], 3);
  t.expect('page(0) lança erro', () => throws(() => pager.page(0)), true);
  t.expect('page(4) lança erro', () => throws(() => pager.page(4)), true);
});

test('Uma página lida duas vezes vem da memória', (t, P) => {
  const disk = file(3);
  const pager = new P.Pager(disk, 4);
  let a!: Page;
  let b!: Page;
  t.do('a = page(2)', () => { a = pager.page(2); });
  t.do('b = page(2)', () => { b = pager.page(2); });
  t.expect('disk.reads', () => disk.reads, 1);
  t.expect('a === b', () => a === b, true);
  t.expect('a.number', () => a.number, 2);
  t.expect('cachedPages()', () => pager.cachedPages(), [2]);
});

test('Um cache cheio solta a página usada há mais tempo', (t, P) => {
  const disk = file(5);
  const pager = new P.Pager(disk, 2);
  t.do('page(2), page(3), page(2)', () => { pager.page(2); pager.page(3); pager.page(2); }, () => pager.cachedPages());
  t.expect('cachedPages(), a usada há mais tempo primeiro', () => pager.cachedPages(), [3, 2]);
  t.do('page(4)', () => { pager.page(4); }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 4]);
  t.expect('disk.reads', () => disk.reads, 3);
  t.do('page(3)', () => { pager.page(3); });
  t.expect('disk.reads: a página 3 foi lida de novo', () => disk.reads, 4);
  t.expect('cachedPages()', () => pager.cachedPages(), [4, 3]);
});

test('Uma página suja fica na memória até o flush', (t, P) => {
  const disk = file(6);
  const pager = new P.Pager(disk, 2);
  let two!: Page;
  t.do('two = page(2); two.data[1] = 42; markDirty(two)', () => {
    two = pager.page(2);
    two.data[1] = 42;
    pager.markDirty(two);
  });
  t.expect('isDirty(2)', () => pager.isDirty(2), true);
  t.expect('isDirty(3)', () => pager.isDirty(3), false);
  t.do('page(3), page(4), page(5), page(6)', () => [3, 4, 5, 6].forEach(n => pager.page(n)), () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 6]);
  t.expect('page(2) === two', () => pager.page(2) === two, true);
  t.expect('page(2).data[1]', () => pager.page(2).data[1], 42);
  t.expect('disk.writes', () => disk.writes, 0);
});

test('Com todas as páginas sujas, o cache passa da capacidade', (t, P) => {
  const pager = new P.Pager(file(4), 1);
  t.do('markDirty(page(2)); markDirty(page(3)); page(4)', () => {
    pager.markDirty(pager.page(2));
    pager.markDirty(pager.page(3));
    pager.page(4);
  }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 4]);
  t.do('page(1)', () => { pager.page(1); }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 1]);
});

test('flush não solta página nenhuma, nem acima da capacidade', (t, P) => {
  const pager = new P.Pager(file(4), 1);
  t.do('com lugar para 1 página: markDirty(page(2)); markDirty(page(3)); markDirty(page(4))', () => {
    [2, 3, 4].forEach(n => pager.markDirty(pager.page(n)));
  }, () => pager.cachedPages());
  t.do('flush()', () => pager.flush(), () => pager.cachedPages());
  t.expect('as páginas 2, 3 e 4 continuam na memória', () => [2, 3, 4].every(n => pager.cachedPages().includes(n)), true);
});

test('flush grava as páginas sujas em ordem, a página 1 inclusive', (t, P) => {
  const disk = file(4);
  const pager = new P.Pager(disk, 8);
  t.do('muda as páginas 4 e 2, markDirty nas duas', () => {
    const four = pager.page(4);
    four.data[9] = 4;
    pager.markDirty(four);
    const two = pager.page(2);
    two.data[9] = 2;
    pager.markDirty(two);
  });
  t.do('flush()', () => pager.flush());
  t.expect('páginas gravadas', () => disk.log, [1, 2, 4]);
  t.expect('o disco tem a mudança na página 2', () => disk.read(2)[9], 2);
  t.expect('o disco tem a mudança na página 4', () => disk.read(4)[9], 4);
  t.expect('isDirty(2)', () => pager.isDirty(2), false);
  t.expect('isDirty(1)', () => pager.isDirty(1), false);
  t.expect('as páginas 2 e 4 continuam na memória', () => [2, 4].every(n => pager.cachedPages().includes(n)), true);
  t.do('flush() de novo, nada sujo', () => pager.flush());
  t.expect('páginas gravadas', () => disk.log, [1, 2, 4]);
});

test('flush não grava as páginas limpas', (t, P) => {
  const disk = file(6);
  const pager = new P.Pager(disk, 8);
  t.do('lê as páginas 2 a 6, markDirty(page(4))', () => {
    [2, 3, 4, 5, 6].forEach(n => pager.page(n));
    pager.markDirty(pager.page(4));
  }, () => pager.cachedPages());
  t.do('flush()', () => pager.flush(), () => pager.cachedPages());
  t.expect('páginas gravadas', () => disk.log, [1, 4]);
});

test('markDirty não muda a ordem do cache', (t, P) => {
  const pager = new P.Pager(file(6), 3);
  let two!: Page;
  t.do('two = page(2); page(3); page(4)', () => { two = pager.page(2); pager.page(3); pager.page(4); }, () => pager.cachedPages());
  t.do('markDirty(two)', () => pager.markDirty(two), () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 4]);
  t.do('page(5)', () => { pager.page(5); }, () => pager.cachedPages());
  t.expect('cachedPages(): a 2 é a mais antiga, mas está suja; sai a 3', () => pager.cachedPages(), [2, 4, 5]);
});

test('Depois do flush, o cache volta a caber na capacidade', (t, P) => {
  const pager = new P.Pager(file(5), 1);
  t.do('com lugar para 1 página: markDirty(page(2)); markDirty(page(3)); markDirty(page(4))', () => {
    [2, 3, 4].forEach(n => pager.markDirty(pager.page(n)));
  }, () => pager.cachedPages());
  t.expect('cachedPages()', () => pager.cachedPages(), [2, 3, 4]);
  t.do('flush()', () => pager.flush(), () => pager.cachedPages());
  t.do('page(5)', () => { pager.page(5); }, () => pager.cachedPages());
  t.expect('cachedPages(): as limpas saíram todas', () => pager.cachedPages(), [5]);
});

test('flush atualiza o cabeçalho do arquivo', (t, P) => {
  const disk = file(2);
  const pager = new P.Pager(disk, 8);
  t.do('markDirty(page(2)); flush()', () => {
    pager.markDirty(pager.page(2));
    pager.flush();
  }, () => ({ changes: getU32(disk.bytes(), Header.CHANGE_COUNTER) }));
  t.expect('contador de mudanças (byte 24)', () => getU32(disk.bytes(), 24), 1);
  t.expect('version-valid-for (byte 92)', () => getU32(disk.bytes(), 92), 1);
  t.do('markDirty(page(2)); flush()', () => {
    pager.markDirty(pager.page(2));
    pager.flush();
  });
  t.expect('contador de mudanças', () => getU32(disk.bytes(), 24), 2);
  t.expect('version-valid-for', () => getU32(disk.bytes(), 92), 2);
  t.expect('número de páginas (byte 28)', () => getU32(disk.bytes(), 28), 2);
  const lagging = file(2);
  t.do('um arquivo com 7 no byte 24 e 3 no byte 92; markDirty(page(2)); flush()', () => {
    const first = lagging.read(1);
    putU32(first, 24, 7);
    putU32(first, 92, 3);
    lagging.write(1, first);
    const other = new P.Pager(lagging, 8);
    other.markDirty(other.page(2));
    other.flush();
  });
  t.expect('contador de mudanças', () => getU32(lagging.bytes(), 24), 8);
  t.expect('version-valid-for recebe o mesmo valor', () => getU32(lagging.bytes(), 92), 8);
});

test('allocate aumenta o arquivo no próximo flush', (t, P) => {
  const disk = file(2);
  const pager = new P.Pager(disk, 8);
  let page!: Page;
  t.do('page = allocate()', () => { page = pager.allocate(); });
  t.expect('page.number', () => page.number, 3);
  t.expect('pageCount', () => pager.pageCount, 3);
  t.expect('a página está em branco', () => page.data.every(b => b === 0), true);
  t.expect('isDirty(3)', () => pager.isDirty(3), true);
  t.expect('page(3) === page', () => pager.page(3) === page, true);
  t.expect('disk.pageCount(), antes do flush', () => disk.pageCount(), 2);
  t.do('page.data[0] = 13; allocate(); flush()', () => {
    page.data[0] = 13;
    pager.allocate();
    pager.flush();
  });
  t.expect('páginas gravadas', () => disk.log, [1, 3, 4]);
  t.expect('disk.pageCount()', () => disk.pageCount(), 4);
  t.expect('número de páginas no cabeçalho', () => getU32(disk.bytes(), 28), 4);
  t.expect('página 3 do disco, byte 0', () => disk.read(3)[0], 13);
});

test('free põe páginas na lista de livres', (t, P) => {
  const pager = new P.Pager(file(6), 16);
  t.expect('free(1) lança erro', () => throws(() => pager.free(1)), true);
  t.expect('free(0) lança erro', () => throws(() => pager.free(0)), true);
  t.expect('free(7) lança erro', () => throws(() => pager.free(7)), true);
  t.expect('lista de livres', () => freeList(pager), { count: 0, trunks: [] });
  t.do('free(3)', () => pager.free(3), () => freeList(pager));
  t.expect('lista de livres', () => freeList(pager), { count: 1, trunks: [[3, []]] });
  t.expect('a página 3 está em branco, fora o cabeçalho do tronco', () => pager.page(3).data.every(b => b === 0), true);
  t.do('free(5)', () => pager.free(5), () => freeList(pager));
  t.do('free(4)', () => pager.free(4), () => freeList(pager));
  t.expect('lista de livres', () => freeList(pager), { count: 3, trunks: [[3, [5, 4]]] });
  t.expect('a página 5 está em branco', () => pager.page(5).data.every(b => b === 0), true);
  t.expect('isDirty(1), o cabeçalho mudou', () => pager.isDirty(1), true);
  t.expect('isDirty(3), o tronco mudou', () => pager.isDirty(3), true);
  t.expect('pageCount não diminui', () => pager.pageCount, 6);
});

test('Um tronco que ganha ou perde uma folha fica sujo', (t, P) => {
  const disk = file(6);
  const pager = new P.Pager(disk, 16);
  t.do('free(3); flush()', () => { pager.free(3); pager.flush(); }, () => freeList(pager));
  t.expect('isDirty(3), o tronco, depois do flush', () => pager.isDirty(3), false);
  t.do('free(5)', () => pager.free(5), () => freeList(pager));
  t.expect('isDirty(3): o tronco ganhou uma folha', () => pager.isDirty(3), true);
  t.do('flush(); allocate()', () => { pager.flush(); pager.allocate(); }, () => freeList(pager));
  t.expect('isDirty(3): o tronco perdeu a folha', () => pager.isDirty(3), true);
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 16)', () => { again = new P.Pager(disk, 16); }, () => freeList(again));
  t.expect('lista de livres, lida de volta', () => freeList(again), { count: 1, trunks: [[3, []]] });
});

test('allocate usa páginas livres antes de aumentar o arquivo', (t, P) => {
  const pager = new P.Pager(file(6), 16);
  t.do('free(3); free(5); free(4)', () => { pager.free(3); pager.free(5); pager.free(4); }, () => freeList(pager));
  const numbers: number[] = [];
  for (let k = 0; k < 4; k++) {
    t.do('allocate()', () => { numbers.push(pager.allocate().number); }, () => freeList(pager));
  }
  t.expect('as páginas alocadas', () => numbers, [4, 5, 3, 7]);
  t.expect('lista de livres', () => freeList(pager), { count: 0, trunks: [] });
  t.expect('pageCount', () => pager.pageCount, 7);
});

test('Uma página tirada da lista de livres volta em branco', (t, P) => {
  const disk = file(3);
  const pager = new P.Pager(disk, 16);
  t.do('page(3).data.fill(7); markDirty; flush(); free(3); free(2)', () => {
    const three = pager.page(3);
    three.data.fill(7);
    pager.markDirty(three);
    pager.flush();
    pager.free(3);
    pager.free(2);
  }, () => freeList(pager));
  let page!: Page;
  t.do('page = allocate()', () => { page = pager.allocate(); }, () => freeList(pager));
  t.expect('page.number', () => page.number, 2);
  t.do('page = allocate()', () => { page = pager.allocate(); }, () => freeList(pager));
  t.expect('page.number', () => page.number, 3);
  t.expect('a página está em branco', () => page.data.every(b => b === 0), true);
});

test('Um tronco cheio começa outro', (t, P) => {
  const pager = new P.Pager(file(1), 16);
  t.do('allocate() 1.018 vezes; flush()', () => {
    for (let k = 0; k < 1018; k++) pager.allocate();
    pager.flush();
  });
  t.do('free(2), free(3), …, free(1019)', () => {
    for (let n = 2; n <= 1019; n++) pager.free(n);
  }, () => freeList(pager));
  // 1.016 folhas por tronco: o tamanho da página / 4 - 8.
  t.expect('lista de livres', () => freeList(pager), { count: 1018, trunks: [[1019, []], [2, [3, 4, 5, -1, 1017, 1018]]] });
  t.expect('o tronco antigo tem 1.016 folhas', () => getU32(pager.page(2).data, 4), 1016);
  t.do('allocate()', () => { pager.allocate(); }, () => freeList(pager));
  t.expect('lista de livres', () => freeList(pager), { count: 1017, trunks: [[2, [3, 4, 5, -1, 1017, 1018]]] });
});

test('Com espaço para uma página, o allocate ainda atualiza a página 1', (t, P) => {
  const disk = file(6);
  t.do('com espaço para 1 página: free(3); free(5); flush()', () => {
    const pager = new P.Pager(disk, 1);
    pager.free(3);
    pager.free(5);
    pager.flush();
  });
  t.do('um pager novo com espaço para 1 página: allocate(); flush()', () => {
    const pager = new P.Pager(disk, 1);
    pager.allocate();
    pager.flush();
  });
  let again!: Pager;
  t.do('again = new Pager(disk, 16)', () => { again = new P.Pager(disk, 16); }, () => freeList(again));
  t.expect('lista de livres, lida de volta', () => freeList(again), { count: 1, trunks: [[3, []]] });
});

test('Uma página marcada como suja depois de sair do cache volta', (t, P) => {
  const disk = file(3);
  const pager = new P.Pager(disk, 1);
  let two!: Page;
  t.do('two = page(2); page(3)', () => { two = pager.page(2); pager.page(3); }, () => pager.cachedPages());
  t.do('two.data[5] = 99; markDirty(two)', () => { two.data[5] = 99; pager.markDirty(two); }, () => pager.cachedPages());
  t.expect('cachedPages() tem a 2', () => pager.cachedPages().includes(2), true);
  t.do('flush()', () => pager.flush());
  t.expect('página 2 do disco, byte 5', () => disk.read(2)[5], 99);
});

test('O objeto marcado como sujo é o que vai para o disco', (t, P) => {
  const disk = file(4);
  const pager = new P.Pager(disk, 1);
  let old!: Page;
  t.do('old = page(2); page(3); page(2) de novo, lida do disco noutro objeto', () => {
    old = pager.page(2);
    pager.page(3);
    pager.page(2);
  }, () => pager.cachedPages());
  t.do('old.data[5] = 99; markDirty(old)', () => { old.data[5] = 99; pager.markDirty(old); }, () => pager.cachedPages());
  t.expect('page(2) === old', () => pager.page(2) === old, true);
  t.do('flush()', () => pager.flush());
  t.expect('página 2 do disco, byte 5', () => disk.read(2)[5], 99);
});

test('O que o flush gravou está lá para um pager novo', (t, P) => {
  const disk = file(1);
  t.do('aloca 4 páginas, escreve nelas, libera 2, flush()', () => {
    const pager = new P.Pager(disk, 2);
    for (let k = 0; k < 4; k++) {
      const page = pager.allocate();
      page.data[100] = page.number;
    }
    pager.free(3);
    pager.free(4);
    pager.flush();
  });
  let again!: Pager;
  t.do('again = new Pager(disk, 2)', () => { again = new P.Pager(disk, 2); }, () => freeList(again));
  t.expect('pageCount', () => again.pageCount, 5);
  t.expect('page(5).data[100]', () => again.page(5).data[100], 5);
  t.expect('lista de livres', () => freeList(again), { count: 2, trunks: [[3, [4]]] });
  t.expect('allocate().number', () => again.allocate().number, 4);
});
