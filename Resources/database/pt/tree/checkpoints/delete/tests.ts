// Testes do deleteRow. As tabelas são montadas com o insertRow de referência, lidas com o Cursor
// de referência, e a forma e a lista de livres saem direto dos bytes.

// A árvore, lida direto dos bytes das páginas. A figura acima dos passos e as conferências da
// forma saem daqui, nunca da peça que está sendo testada.

interface TreeNode {
  page: number;
  leaf: boolean;
  index: boolean;
  // Um rowid por célula numa página de tabela, uma chave inteira por célula numa de índice.
  keys: any[];
  children: number[];
}

function readNode(pager: Pager, n: number): TreeNode {
  const data = pager.page(n).data;
  const start = n === 1 ? 100 : 0;
  const kind = data[start];
  if (kind !== 13 && kind !== 5 && kind !== 10 && kind !== 2) throw new Error(`page ${n} não é uma página de b-tree (tipo ${kind})`);
  const leaf = kind === 13 || kind === 10;
  const index = kind === 10 || kind === 2;
  const keys: any[] = [];
  const children: number[] = [];
  const count = getU16(data, start + 3);
  for (let i = 0; i < count; i++) {
    const at = getU16(data, start + (leaf ? 8 : 12) + 2 * i);
    const body = leaf ? at : at + 4;
    if (!leaf) children.push(getU32(data, at));
    if (index) {
      const size = getVarint(data, body);
      keys.push(decodeRecord(data.subarray(body + size.size, body + size.size + size.value)));
    } else if (leaf) {
      keys.push(getVarint(data, body + getVarint(data, body).size).value);
    } else {
      keys.push(getVarint(data, body).value);
    }
  }
  if (!leaf) children.push(getU32(data, start + 8));
  return { page: n, leaf, index, keys, children };
}

function label(key: any): string {
  const v = Array.isArray(key) ? key[0] : key;
  if (v === null || v === undefined) return 'NULL';
  if (typeof v === 'number') return String(v);
  return v.length > 8 ? v.slice(0, 7) + '…' : v;
}

// Um nível por profundidade, da raiz para baixo: no máximo 4 níveis e 16 páginas por nível.
function shot(pager: Pager, root: number) {
  const levels: object[][] = [];
  let row = [root];
  while (row.length > 0 && levels.length < 4) {
    const next: number[] = [];
    levels.push(row.slice(0, 16).map(n => {
      const node = readNode(pager, n);
      next.push(...node.children);
      const keys = node.leaf
        ? (node.keys.length > 1 ? [node.keys[0], node.keys[node.keys.length - 1]] : node.keys).map(label)
        : node.keys.slice(0, 8).map(label).concat(node.keys.length > 8 ? ['…'] : []);
      return node.index ? { page: n, leaf: node.leaf, keys, index: true } : { page: n, leaf: node.leaf, keys };
    }));
    row = next;
  }
  return { levels };
}

interface Shape {
  // Tabela: todos os rowids em ordem. Índice: todas as chaves em ordem, com as das páginas internas.
  keys: any[];
  // A profundidade de cada folha, sem repetir.
  depths: number[];
  // Todas as páginas da árvore, a raiz inclusive.
  pages: number;
  // O que está errado na forma; vazio quando nada está.
  problems: string[];
}

// Percorre a árvore inteira pelos bytes, na ordem das chaves, e anota o que quebra as regras:
// uma página vista duas vezes, uma página vazia abaixo da raiz, uma chave fora do lugar.
function shape(pager: Pager, root: number, compare: (a: any, b: any) => number = (a, b) => a - b): Shape {
  const out: Shape = { keys: [], depths: [], pages: 0, problems: [] };
  const seen = new Set<number>();
  const visit = (n: number, depth: number, low: any, high: any): void => {
    if (seen.has(n)) {
      out.problems.push(`a página ${n} aparece duas vezes na árvore`);
      return;
    }
    if (seen.size > 5000 || n < 1 || n > pager.pageCount) {
      out.problems.push(`a página ${n} não pode estar na árvore`);
      return;
    }
    seen.add(n);
    const node = readNode(pager, n);
    if (node.keys.length === 0 && n !== root) out.problems.push(`a página ${n} está vazia`);
    const inRange = (k: any) => (low === undefined || compare(k, low) > 0) && (high === undefined || compare(k, high) <= 0);
    const check = (k: any) => {
      if (!inRange(k)) out.problems.push(`página ${n}: a chave ${label(k)} está fora do intervalo do pai`);
    };
    for (let i = 1; i < node.keys.length; i++) {
      if (compare(node.keys[i - 1], node.keys[i]) >= 0) out.problems.push(`página ${n}: chaves fora de ordem`);
    }
    if (node.leaf) {
      if (!out.depths.includes(depth)) out.depths.push(depth);
      node.keys.forEach(k => { check(k); out.keys.push(k); });
      return;
    }
    let from = low;
    node.keys.forEach((k, i) => {
      check(k);
      visit(node.children[i], depth + 1, from, k);
      if (node.index) out.keys.push(k);
      from = k;
    });
    visit(node.children[node.children.length - 1], depth + 1, from, high);
  };
  visit(root, 0, undefined, undefined);
  out.pages = seen.size;
  return out;
}

// Quantas linhas há, com a primeira e a última, para um rótulo curto.
function span(keys: any[]): string {
  return keys.length === 0 ? 'nenhuma' : `${keys.length} (${label(keys[0])} … ${label(keys[keys.length - 1])})`;
}

// A mesma sequência pseudoaleatória em toda execução.
function seeded(seed: number): () => number {
  return () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
}

function shuffle<T>(items: T[], random: () => number): T[] {
  for (let i = items.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [items[i], items[j]] = [items[j], items[i]];
  }
  return items;
}

function throws(action: () => unknown): boolean {
  try {
    action();
    return false;
  } catch {
    return true;
  }
}

// Quantas páginas estão livres, pelo cabeçalho do arquivo na página 1.
function freePages(pager: Pager): number {
  return getU32(pager.page(1).data, Header.FREELIST_COUNT);
}

// Uma tabela de três níveis: 400 linhas de 2.100 bytes, uma por folha, e rowids grandes o
// bastante para alargar as células internas, então 400 linhas não cabem numa página interna.
// Construída uma vez com a referência e guardada como arquivo, porque construir leva mais
// tempo que o próprio teste.
var threeLevelFile: Uint8Array | null = null;

function threeLevels(t: TestContext, P: TestPieces): { pager: Pager; root: number; ids: number[] } {
  const ids = Array.from({ length: 400 }, (_, i) => (i + 1) * 1e12);
  const made = { pager: null as unknown as Pager, root: 2, ids };
  t.do('uma tabela de 400 linhas de 2.100 bytes, rowids de 1e12 a 400e12, em três níveis', () => {
    if (!threeLevelFile) {
      const pager = new Pager(new Disk(), 64);
      const root = pager.allocate();
      root.init(PageKind.TABLE_LEAF);
      for (const id of shuffle(ids.slice(), seeded(11))) insertRow(pager, root.number, id, ['y'.repeat(2100), id]);
      pager.flush();
      threeLevelFile = pager.disk.bytes();
    }
    made.pager = new P.Pager(Disk.fromBytes(threeLevelFile), 64);
  }, () => shot(made.pager, made.root));
  return made;
}

function table(t: TestContext, P: TestPieces, ids: number[], size: number, what: string, capacity = 64, disk = new Disk()): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(disk, capacity), root: 0 };
  t.do(what, () => {
    const page = made.pager.allocate();
    page.init(PageKind.TABLE_LEAF);
    made.root = page.number;
    for (const id of ids) P.insertRow(made.pager, made.root, id, ['r'.repeat(size), id]);
  }, () => shot(made.pager, made.root));
  return made;
}

function remove(t: TestContext, P: TestPieces, pager: Pager, root: number, ids: number[], what: string): boolean[] {
  const results: boolean[] = [];
  t.do(what, () => {
    for (const id of ids) results.push(P.deleteRow(pager, root, id));
  }, () => shot(pager, root));
  return results;
}

function rowids(P: TestPieces, pager: Pager, root: number, limit = 5000): number[] {
  const c = new P.Cursor(pager, root);
  const out: number[] = [];
  for (let ok = c.first(); ok && out.length < limit; ok = c.next()) out.push(c.rowid());
  return out;
}

const range = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => from + i);

// Várias folhas debaixo de uma raiz: rowids de 1 a 400, linhas de uns 60 bytes, embaralhadas.
function twoLevels(t: TestContext, P: TestPieces, capacity = 64, disk = new Disk()) {
  return table(t, P, shuffle(range(1, 400), seeded(9)), 50, 'insere os rowids de 1 a 400, embaralhados', capacity, disk);
}

// Toda página do arquivo é a página 1, uma página da árvore ou uma página livre.
function accounted(pager: Pager, root: number): boolean {
  return 1 + shape(pager, root).pages + freePages(pager) === pager.pageCount;
}

test('Remover um rowid que não está lá não muda nada', (t, P) => {
  const ids = range(1, 200).map(i => i * 10);
  const { pager, root } = table(t, P, ids, 50, 'insere os rowids 10, 20, …, 2000');
  const before = JSON.stringify(shot(pager, root));
  const results = remove(t, P, pager, root, [5, 15, 2001, 0], 'deleteRow 5, 15, 2001, 0');
  t.expect('os resultados', () => results, [false, false, false, false]);
  t.expect('a árvore não mudou', () => JSON.stringify(shot(pager, root)) === before, true);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(ids));
});

test('Remover uma linha', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  t.expect('deleteRow(200)', () => P.deleteRow(pager, root, 200), true);
  t.expect('deleteRow(200) de novo', () => P.deleteRow(pager, root, 200), false);
  const c = new P.Cursor(pager, root);
  t.expect('cursor.seek(200)', () => c.seek(200), false);
  t.expect('cursor.rowid()', () => c.rowid(), 201);
  t.expect('as outras linhas', () => rowids(P, pager, root).join(',') === range(1, 400).filter(i => i !== 200).join(','), true);
  t.expect('problemas', () => shape(pager, root).problems, []);
});

test('A folha raiz pode ficar vazia', (t, P) => {
  const { pager, root } = table(t, P, [1, 2], 10, 'insere os rowids 1, 2');
  const results = remove(t, P, pager, root, [2, 1], 'deleteRow 2, 1');
  t.expect('os resultados', () => results, [true, true]);
  t.expect('a raiz continua uma folha de tabela (tipo 13)', () => pager.page(root).data[0], 13);
  t.expect('células na raiz', () => readNode(pager, root).keys.length, 0);
  t.expect('páginas livres', () => freePages(pager), 0);
  t.expect('rowids', () => rowids(P, pager, root), []);
});

test('Uma folha vazia sai da árvore e vai para a lista de livres', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const leaf = readNode(pager, root).children[1];
  const doomed = readNode(pager, leaf).keys;
  const pages = shape(pager, root).pages;
  const results = remove(t, P, pager, root, doomed, `remove todas as linhas da página ${leaf}, a segunda folha`);
  t.expect('todo deleteRow devolveu true', () => results.every(r => r), true);
  t.expect('páginas na árvore', () => shape(pager, root).pages, pages - 1);
  t.expect('páginas livres', () => freePages(pager), 1);
  t.expect('a primeira página livre (byte 32 do cabeçalho)', () => getU32(pager.page(1).data, Header.FIRST_FREELIST_TRUNK), leaf);
  t.expect('problemas', () => shape(pager, root).problems, []);
  t.expect('rowids', () => rowids(P, pager, root).join(',') === range(1, 400).filter(i => !doomed.includes(i)).join(','), true);
});

test('Esvaziar a folha mais à direita', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const children = readNode(pager, root).children;
  const leaf = children[children.length - 1];
  const doomed = readNode(pager, leaf).keys;
  remove(t, P, pager, root, doomed, `remove todas as linhas da página ${leaf}, o filho da direita da raiz`);
  t.expect('o filho da direita da raiz', () => readNode(pager, root).children.slice(-1)[0], children[children.length - 2]);
  t.expect('páginas livres', () => freePages(pager), 1);
  t.expect('problemas', () => shape(pager, root).problems, []);
  t.expect('o último rowid', () => rowids(P, pager, root).slice(-1)[0], doomed[0] - 1);
});

test('Uma raiz que fica com um filho só toma o lugar dele', (t, P) => {
  const { pager, root } = table(t, P, [1, 2, 3, 4, 5], 1000, 'insere 5 linhas de 1.000 bytes: uma raiz e 2 folhas');
  const [left, right] = readNode(pager, root).children;
  const keep = readNode(pager, right).keys;
  remove(t, P, pager, root, readNode(pager, left).keys, `remove todas as linhas da página ${left}`);
  t.expect('a página da raiz', () => root, 2);
  t.expect('a raiz volta a ser uma folha de tabela (tipo 13)', () => pager.page(root).data[0], 13);
  t.expect('as linhas na raiz', () => readNode(pager, root).keys, keep);
  t.expect('páginas livres', () => freePages(pager), 2);
  t.expect('pageCount', () => pager.pageCount, 4);
});

test('Remover tudo libera todas as páginas menos a raiz', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const results = remove(t, P, pager, root, shuffle(range(1, 400), seeded(31)), 'remove os rowids de 1 a 400, embaralhados');
  t.expect('todo deleteRow devolveu true', () => results.every(r => r), true);
  t.expect('a raiz é uma folha vazia', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 0]);
  t.expect('páginas livres', () => freePages(pager), pager.pageCount - 2);
});

test('As chaves ainda separam os filhos depois de muitas remoções', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const random = seeded(12);
  const doomed = range(1, 400).filter(() => random() < 0.6);
  remove(t, P, pager, root, shuffle(doomed.slice(), random), `remove ${doomed.length} linhas sorteadas`);
  const s = shape(pager, root);
  t.expect('problemas', () => s.problems, []);
  t.expect('todas as folhas têm a mesma profundidade', () => s.depths.length, 1);
  t.expect('toda página está na árvore ou livre', () => accounted(pager, root), true);
  t.expect('rowids', () => s.keys.join(',') === range(1, 400).filter(i => !doomed.includes(i)).join(','), true);
});

test('Páginas liberadas voltam a ser usadas', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  remove(t, P, pager, root, range(1, 300), 'remove os rowids de 1 a 300');
  const pages = pager.pageCount;
  t.expect('páginas livres', () => freePages(pager) > 0, true);
  t.do('insere os rowids de 1001 a 1300 com o insertRow de referência', () => {
    for (let id = 1001; id <= 1300; id++) P.insertRow(pager, root, id, ['r'.repeat(50), id]);
  }, () => shot(pager, root));
  t.expect('o arquivo só cresceu depois que a lista de livres acabou', () => pager.pageCount === pages || freePages(pager) === 0, true);
  t.expect('toda página está na árvore ou livre', () => accounted(pager, root), true);
});

test('Uma árvore de três níveis encolhe até a raiz', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const order = shuffle(ids.slice(), seeded(13));
  remove(t, P, pager, root, order.slice(0, 250), 'remove 250 delas, embaralhadas');
  const left = order.slice(250).sort((a, b) => a - b);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(left));
  t.expect('toda página está na árvore ou livre', () => accounted(pager, root), true);
  remove(t, P, pager, root, order.slice(250), 'remove as outras 150');
  t.expect('a raiz é uma folha vazia', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 0]);
  t.expect('páginas livres', () => freePages(pager), pager.pageCount - 2);
});

test('As folhas ficam na mesma profundidade ao remover pela esquerda', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const order = ids.slice();
  let uneven = 0;
  const problems: string[] = [];
  t.do('remover a partir do menor rowid, lendo a árvore a cada 10', () => {
    order.slice(0, -1).forEach((id, i) => {
      P.deleteRow(pager, root, id);
      if (i % 10 !== 9) return;
      const s = shape(pager, root);
      if (s.depths.length > 1) uneven++;
      problems.push(...s.problems.slice(0, 1));
    });
  }, () => shot(pager, root));
  t.expect('vezes em que as folhas estavam em profundidades diferentes', () => uneven, 0);
  t.expect('problemas vistos no caminho', () => problems.slice(0, 3), []);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(order.slice(-1)));
  t.expect('a raiz é uma folha com uma linha', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 1]);
  t.expect('toda página está na árvore ou livre', () => accounted(pager, root), true);
});

test('As folhas ficam na mesma profundidade ao remover pela direita', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const order = ids.slice().reverse();
  let uneven = 0;
  const problems: string[] = [];
  t.do('remover a partir do maior rowid, lendo a árvore a cada 10', () => {
    order.slice(0, -1).forEach((id, i) => {
      P.deleteRow(pager, root, id);
      if (i % 10 !== 9) return;
      const s = shape(pager, root);
      if (s.depths.length > 1) uneven++;
      problems.push(...s.problems.slice(0, 1));
    });
  }, () => shot(pager, root));
  t.expect('vezes em que as folhas estavam em profundidades diferentes', () => uneven, 0);
  t.expect('problemas vistos no caminho', () => problems.slice(0, 3), []);
  t.expect('rowids', () => span(rowids(P, pager, root)), span(order.slice(-1)));
  t.expect('a raiz é uma folha com uma linha', () => [pager.page(root).data[0], readNode(pager, root).keys.length], [13, 1]);
  t.expect('toda página está na árvore ou livre', () => accounted(pager, root), true);
});

test('Toda mudança chega ao disco', (t, P) => {
  const disk = new Disk();
  const { pager, root } = twoLevels(t, P, 4, disk);
  t.do('flush()', () => pager.flush());
  remove(t, P, pager, root, range(50, 350), 'com lugar para 4 páginas, remove os rowids de 50 a 350');
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 4)', () => { again = new P.Pager(disk, 4); }, () => shot(again, root));
  const left = range(1, 400).filter(i => i < 50 || i > 350);
  t.expect('rowids, lidos de novo', () => rowids(P, again, root).join(',') === left.join(','), true);
  t.expect('problemas, lidos de novo', () => shape(again, root).problems, []);
  t.expect('toda página está na árvore ou livre, lido de novo', () => accounted(again, root), true);
});
