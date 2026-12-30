// Testes do insertRow. Cada tabela começa como uma folha vazia; as linhas voltam pelo Cursor de
// referência, e a forma da árvore sai direto dos bytes.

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
  } catch (e) {
    if (__tests.isMistake(e)) throw e;
    return true;
  }
}

// Quantas páginas estão livres, pelo cabeçalho do arquivo na página 1.
function freePages(pager: Pager): number {
  return getU32(pager.page(1).data, Header.FREELIST_COUNT);
}

function empty(t: TestContext, P: TestPieces, capacity = 64): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(new Disk(), capacity), root: 0 };
  t.do('root = allocate(); root.init(13)', () => {
    const page = made.pager.allocate();
    page.init(PageKind.TABLE_LEAF);
    made.root = page.number;
  }, () => shot(made.pager, made.root));
  return made;
}

function insertAll(t: TestContext, P: TestPieces, pager: Pager, root: number, rows: [number, Value[]][], what: string): void {
  t.do(what, () => {
    for (const [id, values] of rows) P.insertRow(pager, root, id, values);
  }, () => shot(pager, root));
}

// Todas as linhas, lidas com o cursor de referência: [rowid, valores].
function rows(P: TestPieces, pager: Pager, root: number, limit = 5000): [number, Value[]][] {
  const c = new P.Cursor(pager, root);
  const out: [number, Value[]][] = [];
  for (let ok = c.first(); ok && out.length < limit; ok = c.next()) out.push([c.rowid(), c.record()]);
  return out;
}

function same(a: [number, Value[]][], b: [number, Value[]][]): boolean {
  return JSON.stringify(a) === JSON.stringify(b);
}

const range = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => from + i);

function sorted(list: [number, Value[]][]): [number, Value[]][] {
  return list.slice().sort((a, b) => a[0] - b[0]);
}

test('A primeira linha entra na raiz vazia', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[1, ['ana', 30]]], "insertRow(1, ['ana', 30])");
  t.expect('as linhas', () => rows(P, pager, root), [[1, ['ana', 30]]]);
  t.expect('pageCount', () => pager.pageCount, 2);
});

test('As linhas voltam na ordem do rowid', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[5, ['e']], [1, ['a', null]], [3, [2.5]], [2, []]], 'insertRow 5, 1, 3, 2');
  t.expect('as linhas', () => rows(P, pager, root), [[1, ['a', null]], [2, []], [3, [2.5]], [5, ['e']]]);
});

test('Um rowid que já existe é recusado', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[7, ['first']], [8, ['other']]], 'insertRow 7, 8');
  t.do('flush()', () => pager.flush());
  let message = '';
  t.do("insertRow(7, ['second'])", () => {
    try {
      P.insertRow(pager, root, 7, ['second']);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      message = String((e as Error).message);
    }
  }, () => shot(pager, root));
  t.expect('o erro começa com "UNIQUE constraint failed"', () => message.startsWith('UNIQUE constraint failed'), true);
  t.expect('as linhas', () => rows(P, pager, root), [[7, ['first']], [8, ['other']]]);
  t.expect('isDirty(root): nada mudou, nada ficou sujo', () => pager.isDirty(root), false);
});

test('Uma linha grande demais para uma página é recusada', (t, P) => {
  const { pager, root } = empty(t, P);
  // 4.055 letras: um registro de 4.058 bytes, uma célula de 2 + 1 + 4.058 = 4.061 bytes.
  insertAll(t, P, pager, root, [[1, ['x'.repeat(4055)]]], "insertRow(1, ['x' × 4.055]), uma célula de 4.061 bytes");
  t.do('flush()', () => pager.flush());
  let error = '';
  t.do("insertRow(2, ['x' × 4.056]), uma célula de 4.062 bytes", () => {
    try {
      P.insertRow(pager, root, 2, ['x'.repeat(4056)]);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      error = (e as Error).name;
    }
  }, () => shot(pager, root));
  t.expect('o erro', () => error, 'RangeError');
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), [1]);
  t.expect('pageCount', () => pager.pageCount, 2);
  t.expect('isDirty(root): nada mudou, nada ficou sujo', () => pager.isDirty(root), false);
});

test('A primeira divisão mantém a raiz na página dela', (t, P) => {
  const { pager, root } = empty(t, P);
  const big = (id: number): [number, Value[]] => [id, ['z'.repeat(1000), id]];
  insertAll(t, P, pager, root, [1, 2, 3, 4].map(big), 'insere 4 linhas de 1.000 bytes');
  t.expect('a raiz ainda é uma folha', () => readNode(pager, root).leaf, true);
  insertAll(t, P, pager, root, [big(5)], 'insere uma quinta');
  t.expect('a página da raiz', () => root, 2);
  t.expect('a raiz é interna (tipo 5)', () => pager.page(root).data[0], 5);
  t.expect('os filhos da raiz: a metade da esquerda na página 3, a da direita na 4', () => readNode(pager, root).children, [3, 4]);
  t.expect('pageCount', () => pager.pageCount, 4);
  t.expect('freeSpace() da raiz: 4.084 menos uma célula de 5 bytes e o ponteiro dela', () => pager.page(root).freeSpace(), 4077);
  t.expect('problemas', () => shape(pager, root).problems, []);
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), [1, 2, 3, 4, 5]);
});

// Linhas iguais: um texto de 100 letras é um registro de 103 bytes e, com rowid até 127, uma
// célula de 105. Com o ponteiro, 107 bytes por linha; 38 delas cabem numa folha.
const even = (id: number): [number, Value[]] => [id, ['s'.repeat(100)]];

test('Uma folha cheia se divide na metade dos bytes', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, range(1, 38).map(even), 'insere os rowids de 1 a 38, 107 bytes cada com o ponteiro');
  t.expect('a raiz ainda é uma folha, com 22 bytes livres', () => [readNode(pager, root).leaf, pager.page(root).freeSpace()], [true, 22]);
  insertAll(t, P, pager, root, [even(39)], 'insertRow(39): 39 × 107 = 4.173 bytes, e a metade é 2.086,5');
  t.expect('pageCount: duas páginas novas', () => pager.pageCount, 4);
  t.expect('página 3: a 20ª célula é a que chega à metade (2.140)', () => span(readNode(pager, 3).keys), span(range(1, 20)));
  t.expect('página 4: o resto', () => span(readNode(pager, 4).keys), span(range(21, 39)));
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4], [20]]);
  insertAll(t, P, pager, root, range(40, 59).map(even), 'insere os rowids de 40 a 59: a página 4 enche e se divide');
  t.expect('página 4: fica com a metade da esquerda', () => span(readNode(pager, 4).keys), span(range(21, 40)));
  t.expect('página 5, nova: a metade da direita', () => span(readNode(pager, 5).keys), span(range(41, 59)));
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4, 5], [20, 40]]);
});

test('A célula que cai bem na metade é a última da parte esquerda', (t, P) => {
  const { pager, root } = empty(t, P);
  // 1.200 letras: um registro de 1.203 bytes, uma célula de 1.206, e 1.208 com o ponteiro.
  const quarter = (id: number): [number, Value[]] => [id, ['q'.repeat(1200)]];
  insertAll(t, P, pager, root, [1, 2, 3].map(quarter), 'insere os rowids 1 a 3, de 1.208 bytes cada um com o ponteiro');
  insertAll(t, P, pager, root, [quarter(4)], 'insertRow(4): 4 × 1.208 = 4.832 bytes, e a metade é 2.416, duas células');
  t.expect('pageCount: duas páginas novas', () => pager.pageCount, 4);
  t.expect('página 3: a soma chega à metade na segunda célula', () => readNode(pager, 3).keys, [1, 2]);
  t.expect('página 4: as outras duas', () => readNode(pager, 4).keys, [3, 4]);
});

test('A página nova entra no pai logo depois da que se dividiu', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, range(89, 127).reverse().map(even), 'insere os rowids de 127 a 89, do maior para o menor');
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4], [108]]);
  insertAll(t, P, pager, root, range(70, 88).reverse().map(even), 'insere os rowids de 88 a 70: a página 3 enche e se divide');
  t.expect('página 3: fica com a metade da esquerda', () => span(readNode(pager, 3).keys), span(range(70, 89)));
  t.expect('página 5, nova: a metade da direita', () => span(readNode(pager, 5).keys), span(range(90, 108)));
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 5, 4], [89, 108]]);
  t.expect('problemas', () => shape(pager, root).problems, []);
});

test('A metade é dos bytes, não das células', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, [[1, ['B'.repeat(3000)]]], 'insertRow(1, um texto de 3.000 bytes): 3.008 bytes com o ponteiro');
  insertAll(t, P, pager, root, range(2, 11).map(even), 'insere os rowids de 2 a 11, de 107 bytes: ainda cabem');
  t.expect('a raiz ainda é uma folha', () => readNode(pager, root).leaf, true);
  insertAll(t, P, pager, root, [even(12)], 'insertRow(12): 3.008 + 11 × 107 = 4.185 bytes, e a metade é 2.092,5');
  t.expect('pageCount', () => pager.pageCount, 4);
  t.expect('página 3: a primeira célula já passa da metade', () => readNode(pager, 3).keys, [1]);
  t.expect('página 4: as outras 11', () => span(readNode(pager, 4).keys), span(range(2, 12)));
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4], [1]]);
});

test('O ponteiro de cada célula entra na soma', (t, P) => {
  const { pager, root } = empty(t, P);
  const tiny = (id: number): [number, Value[]] => [id, [null]];
  insertAll(t, P, pager, root, [[1, ['B'.repeat(1500)]]], 'insertRow(1, um texto de 1.500 bytes)');
  insertAll(t, P, pager, root, range(2, 127).map(tiny), 'insere os rowids de 2 a 127, de 6 bytes cada um com o ponteiro');
  insertAll(t, P, pager, root, range(128, 400).map(tiny), 'insere os rowids de 128 a 400, de 7 bytes cada um com o ponteiro: a página enche e se divide');
  t.expect('página 3: 1.508 + 90 × 6 = 2.048 é a primeira soma que passa da metade de 4.091', () => span(readNode(pager, 3).keys), span(range(1, 91)));
});

test('As chaves internas separam os filhos', (t, P) => {
  const { pager, root } = empty(t, P);
  const random = seeded(21);
  const list: [number, Value[]][] = shuffle(Array.from({ length: 400 }, (_, i) => i * 5 + 1), random)
    .map(id => [id, ['row ' + id, 'w'.repeat(Math.floor(random() * 150))]]);
  insertAll(t, P, pager, root, list, 'insere 400 linhas embaralhadas');
  const s = shape(pager, root);
  t.expect('problemas', () => s.problems, []);
  t.expect('profundidade das folhas', () => s.depths, [1]);
  t.expect('rowids, pelos bytes', () => s.keys.join(',') === sorted(list).map(r => r[0]).join(','), true);
});

test('Linhas inseridas em ordem', (t, P) => {
  const { pager, root } = empty(t, P);
  const list: [number, Value[]][] = Array.from({ length: 500 }, (_, i) => [i + 1, ['n' + (i + 1), i * 0.5]]);
  insertAll(t, P, pager, root, list, 'insere os rowids de 1 a 500 em ordem');
  const s = shape(pager, root);
  t.expect('problemas', () => s.problems, []);
  t.expect('todas as folhas têm a mesma profundidade', () => s.depths.length, 1);
  t.expect('toda página menos a 1 está na árvore', () => s.pages, pager.pageCount - 1);
  t.expect('as linhas', () => same(rows(P, pager, root), list), true);
});

test('Linhas de tamanhos diferentes em ordem aleatória', (t, P) => {
  const { pager, root } = empty(t, P);
  const random = seeded(8);
  const list: [number, Value[]][] = shuffle(Array.from({ length: 500 }, (_, i) => i + 1), random)
    .map(id => [id, [id % 9 === 0 ? null : 'v'.repeat(Math.floor(random() * 1200)), id]]);
  insertAll(t, P, pager, root, list, 'insere 500 linhas de 0 a 1.200 bytes, embaralhadas');
  const s = shape(pager, root);
  t.expect('problemas', () => s.problems, []);
  t.expect('todas as folhas têm a mesma profundidade', () => s.depths.length, 1);
  t.expect('toda página menos a 1 está na árvore', () => s.pages, pager.pageCount - 1);
  t.expect('as linhas', () => same(rows(P, pager, root), sorted(list)), true);
});

test('Linhas que precisam de uma página cada', (t, P) => {
  const { pager, root } = empty(t, P);
  const list: [number, Value[]][] = shuffle(Array.from({ length: 20 }, (_, i) => i + 1), seeded(2)).map(id => [id, ['p'.repeat(3000 + id)]]);
  insertAll(t, P, pager, root, list, 'insere 20 linhas de uns 3.000 bytes');
  const s = shape(pager, root);
  t.expect('problemas', () => s.problems, []);
  t.expect('profundidade das folhas', () => s.depths, [1]);
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), Array.from({ length: 20 }, (_, i) => i + 1));
});

test('Uma linha grande entre pequenas divide a folha em três', (t, P) => {
  const { pager, root } = empty(t, P);
  const small: [number, Value[]][] = Array.from({ length: 300 }, (_, i) => [2 * (i + 1), ['s'.repeat(20)]]);
  insertAll(t, P, pager, root, small, 'inserir 300 linhas de uns 25 bytes, rowids 2, 4, …, 600');
  insertAll(t, P, pager, root, [[229, ['b'.repeat(4000)]]], 'insertRow(229, um texto de 4.000 bytes), no meio de uma folha');
  const s = shape(pager, root);
  t.expect('problems', () => s.problems, []);
  t.expect('as folhas estão todas na mesma profundidade', () => s.depths.length, 1);
  t.expect('as linhas', () => same(rows(P, pager, root), sorted([...small, [229, ['b'.repeat(4000)]]])), true);
});

test('Três partes: cada página cheia antes de começar a próxima', (t, P) => {
  const { pager, root } = empty(t, P);
  insertAll(t, P, pager, root, range(1, 30).map(i => even(i * 4)), 'insere 30 linhas de 107 bytes, rowids 4, 8, …, 120');
  const big: [number, Value[]] = [42, ['b'.repeat(4000)]];
  insertAll(t, P, pager, root, [big], 'insertRow(42, um texto de 4.000 bytes): 4.008 bytes com o ponteiro, entre o 40 e o 44');
  t.expect('pageCount: três páginas novas', () => pager.pageCount, 5);
  t.expect('página 3: as 10 linhas antes dela', () => span(readNode(pager, 3).keys), span(range(1, 10).map(i => i * 4)));
  t.expect('página 4: ela sozinha, porque a linha seguinte não cabe junto', () => readNode(pager, 4).keys, [42]);
  t.expect('página 5: as 20 depois dela', () => span(readNode(pager, 5).keys), span(range(11, 30).map(i => i * 4)));
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4, 5], [40, 42]]);
  const other: [number, Value[]] = [102, ['c'.repeat(4000)]];
  insertAll(t, P, pager, root, [other], 'insertRow(102, outro texto de 4.000 bytes), no meio da página 5, que não é a raiz');
  t.expect('página 5: fica com a primeira parte', () => span(readNode(pager, 5).keys), span(range(11, 25).map(i => i * 4)));
  t.expect('página 6: ela sozinha', () => readNode(pager, 6).keys, [102]);
  t.expect('página 7: o resto', () => span(readNode(pager, 7).keys), span(range(26, 30).map(i => i * 4)));
  t.expect('a raiz: [filhos, chaves]', () => [readNode(pager, root).children, readNode(pager, root).keys], [[3, 4, 5, 6, 7], [40, 42, 100, 102]]);
  t.expect('problemas', () => shape(pager, root).problems, []);
});

test('A árvore ganha um terceiro nível, e a raiz fica onde está', (t, P) => {
  const { pager, root } = empty(t, P);
  // Linhas de 2.100 bytes ocupam uma folha cada, e rowids grandes alargam as células internas:
  // 400 linhas não cabem numa página interna.
  const list: [number, Value[]][] = shuffle(Array.from({ length: 400 }, (_, i) => (i + 1) * 1e12), seeded(4)).map(id => [id, ['y'.repeat(2100)]]);
  insertAll(t, P, pager, root, list, 'insere 400 linhas de 2.100 bytes');
  const s = shape(pager, root);
  t.expect('problemas', () => s.problems, []);
  t.expect('profundidade das folhas', () => s.depths, [2]);
  t.expect('a página da raiz', () => root, 2);
  t.expect('a raiz é interna (tipo 5)', () => pager.page(root).data[0], 5);
  t.expect('rowids, pelos bytes', () => span(s.keys), span(sorted(list).map(r => r[0])));
});

test('Rowids de 0 a 2^53 - 1', (t, P) => {
  const { pager, root } = empty(t, P);
  const ids = [2 ** 53 - 1, 0, 2 ** 40, 1, 127, 128, 2 ** 31];
  insertAll(t, P, pager, root, ids.map(id => [id, [id]]), 'insere os rowids 2^53 - 1, 0, 2^40, 1, 127, 128, 2^31');
  t.expect('rowids', () => rows(P, pager, root).map(r => r[0]), ids.slice().sort((a, b) => a - b));
});

test('Toda mudança chega ao disco', (t, P) => {
  const disk = new Disk();
  const { pager, root } = (() => {
    const made = { pager: new P.Pager(disk, 4), root: 0 };
    t.do('um pager com lugar para 4 páginas; root = allocate(); root.init(13)', () => {
      const page = made.pager.allocate();
      page.init(PageKind.TABLE_LEAF);
      made.root = page.number;
    });
    return made;
  })();
  const list: [number, Value[]][] = shuffle(Array.from({ length: 600 }, (_, i) => i + 1), seeded(17)).map(id => [id, ['d'.repeat(100), id]]);
  insertAll(t, P, pager, root, list.slice(0, 300), 'insere 300 linhas embaralhadas');
  t.do('flush()', () => pager.flush());
  insertAll(t, P, pager, root, list.slice(300), 'insere mais 300');
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 4)', () => { again = new P.Pager(disk, 4); });
  const s = shape(again, root);
  t.expect('problemas, lidos de novo', () => s.problems, []);
  t.expect('rowids, lidos de novo', () => span(s.keys), span(sorted(list).map(r => r[0])));
  t.expect('as linhas, lidas de novo', () => same(rows(P, again, root), sorted(list)), true);
});
