// Testes do índice: o compareKeys sozinho, depois índices montados com o seu indexInsert e lidos
// com o seu IndexCursor. A forma e as chaves em ordem também saem direto dos bytes.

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

const sign = (n: number) => (n < 0 ? -1 : n > 0 ? 1 : 0);

function compares(t: TestContext, P: TestPieces, a: Value[], b: Value[], expected: number): void {
  t.expect(`sign(compareKeys(${JSON.stringify(a)}, ${JSON.stringify(b)}))`, () => sign(P.compareKeys(a, b)), expected);
}

function index(t: TestContext, P: TestPieces, keys: Value[][], what: string, capacity = 64, disk = new Disk()): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(disk, capacity), root: 0 };
  t.do(what, () => {
    const page = made.pager.allocate();
    page.init(PageKind.INDEX_LEAF);
    made.root = page.number;
    for (const key of keys) P.indexInsert(made.pager, made.root, key);
  }, () => shot(made.pager, made.root));
  return made;
}

// As chaves de first() em diante, com um limite caso next() nunca acabe.
function scan(c: IndexCursor, limit: number): Value[][] {
  const out: Value[][] = [];
  for (let ok = c.first(); ok && out.length < limit; ok = c.next()) out.push(c.key());
  return out;
}

// Chaves que ficam na mesma ordem do número delas: ['k00007', 7].
const key = (i: number, width = 0): Value[] => ['k' + String(i).padStart(5, '0') + 'q'.repeat(width), i];

const range = (from: number, to: number) => Array.from({ length: to - from + 1 }, (_, i) => from + i);

function inOrder(list: Value[][]): string {
  return list.map(k => JSON.stringify(k)).join('|');
}

test('NULL, depois números, depois texto', (t, P) => {
  compares(t, P, [null], [0], -1);
  compares(t, P, [-1e300], ['-'], -1);
  compares(t, P, [99], ['1'], -1);
  compares(t, P, [''], [null], 1);
  compares(t, P, ['a'], [5], 1);
  compares(t, P, [null], [null], 0);
});

test('Números se comparam pelo valor, inteiros e reais do mesmo jeito', (t, P) => {
  compares(t, P, [2], [10], -1);
  compares(t, P, [2], [2.0], 0);
  compares(t, P, [-1.5], [-1], -1);
  compares(t, P, [3], [2.5], 1);
  compares(t, P, [2 ** 53 - 1], [2 ** 53 - 2], 1);
});

test('Texto se compara por code point', (t, P) => {
  compares(t, P, ['B'], ['a'], -1);
  compares(t, P, ['abc'], ['abd'], -1);
  compares(t, P, ['ab'], ['abc'], -1);
  compares(t, P, ['é'], ['z'], 1);
  compares(t, P, ['\uFFFD'], ['😀'], -1);
  compares(t, P, ['ação'], ['ação'], 0);
});

test('Uma chave mais curta é igual às chaves que ela começa', (t, P) => {
  compares(t, P, ['ana'], ['ana', 7], 0);
  compares(t, P, ['ana', 3], ['ana', 7], -1);
  compares(t, P, ['ana', 7], ['bia'], -1);
  compares(t, P, [], [null, 1], 0);
  compares(t, P, ['ana', 7, 1], ['ana', 7, 2], -1);
  compares(t, P, ['ana', 7, 'b'], ['ana', 7, 'a'], 1);
});

test('As entradas voltam na ordem das chaves', (t, P) => {
  const keys: Value[][] = [['b', 1], ['a', 2], ['c', 3], ['b', 0], [null, 4], [2.5, 5]];
  const { pager, root } = index(t, P, keys, 'indexInsert de 6 chaves');
  const c = new P.IndexCursor(pager, root);
  t.expect('chaves de first() em diante com next()', () => scan(c, 20), [[null, 4], [2.5, 5], ['a', 2], ['b', 0], ['b', 1], ['c', 3]]);
  t.expect('c.valid no fim', () => c.valid, false);
  t.expect('c.next() de novo', () => c.next(), false);
});

test('seek() para na primeira entrada com um valor', (t, P) => {
  const { pager, root } = index(t, P, [['b', 1], ['a', 2], ['b', 0], ['d', 9]], 'indexInsert de 4 chaves');
  const c = new P.IndexCursor(pager, root);
  t.expect("c.seek(['b'])", () => c.seek(['b']), true);
  t.expect('c.key()', () => c.key(), ['b', 0]);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.key()', () => c.key(), ['b', 1]);
  t.expect("c.seek(['c'])", () => c.seek(['c']), false);
  t.expect('c.key()', () => c.key(), ['d', 9]);
  t.expect("c.seek(['e'])", () => c.seek(['e']), false);
  t.expect('c.valid', () => c.valid, false);
  const empty = index(t, P, [], 'um índice vazio');
  t.expect('first() num índice vazio', () => new P.IndexCursor(empty.pager, empty.root).first(), false);
});

test('Um cursor novo não está em entrada nenhuma', (t, P) => {
  const { pager, root } = index(t, P, [['b', 1], ['a', 2]], 'indexInsert de 2 chaves');
  let c!: IndexCursor;
  t.do('c = new IndexCursor(pager, root)', () => { c = new P.IndexCursor(pager, root); });
  t.expect('c.valid, antes de qualquer movimento', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.key()', () => c.key(), ['a', 2]);
  t.expect("c.seek(['z']), depois da última", () => c.seek(['z']), false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.first() de novo', () => c.first(), true);
  t.expect('c.key()', () => c.key(), ['a', 2]);
});

test('Uma chave grande demais para uma página de índice é recusada', (t, P) => {
  // n letras e rowid 1: um registro de n + 4 bytes, uma célula de n + 6.
  const { pager, root } = index(t, P, [['x'.repeat(996), 1]], "indexInsert(['x' × 996, 1]), uma célula de 1.002 bytes");
  t.do('flush()', () => pager.flush());
  let error = '';
  t.do("indexInsert(['x' × 997, 1]), uma célula de 1.003 bytes", () => {
    try {
      P.indexInsert(pager, root, ['x'.repeat(997), 1]);
    } catch (e) {
      if (__tests.isMistake(e)) throw e;
      error = (e as Error).name;
    }
  }, () => shot(pager, root));
  t.expect('o erro', () => error, 'RangeError');
  t.expect('entradas', () => shape(pager, root, compareKeys).keys.length, 1);
  t.expect('isDirty(root): nada mudou, nada ficou sujo', () => pager.isDirty(root), false);
});

test('A primeira divisão manda a entrada do meio para cima', (t, P) => {
  const keys = [1, 2, 3, 4, 5].map(i => key(i, 900));
  const { pager, root } = index(t, P, keys.slice(0, 4), 'indexInsert de 4 chaves de uns 900 bytes');
  t.expect('a raiz ainda é uma folha', () => readNode(pager, root).leaf, true);
  t.do('indexInsert de uma quinta', () => P.indexInsert(pager, root, keys[4]), () => shot(pager, root));
  const top = readNode(pager, root);
  t.expect('a página da raiz', () => root, 2);
  t.expect('a raiz é uma página interna de índice (tipo 2)', () => pager.page(root).data[0], 2);
  t.expect('entradas na raiz', () => top.keys.length, 1);
  t.expect('os filhos da raiz: a metade da esquerda na página 3, a da direita na 4', () => top.children, [3, 4]);
  const s = shape(pager, root, compareKeys);
  t.expect('problemas', () => s.problems, []);
  t.expect('cada entrada uma vez, em ordem', () => inOrder(s.keys), inOrder(keys));
});

// Os rowids das entradas de uma página, na ordem em que estão nela.
const ids = (pager: Pager, n: number) => readNode(pager, n).keys.map(k => k[1] as number);

test('Uma folha cheia se divide na metade dos bytes, e a entrada do meio sobe', (t, P) => {
  // key(i, 100) com i de 2 a 127: um registro de 111 bytes, uma célula de 112, 114 com o ponteiro.
  const { pager, root } = index(t, P, range(2, 36).map(i => key(i, 100)), 'indexInsert de 35 chaves de 114 bytes com o ponteiro, rowids de 2 a 36');
  t.expect('a raiz ainda é uma folha, com 98 bytes livres', () => [readNode(pager, root).leaf, pager.page(root).freeSpace()], [true, 98]);
  t.do('indexInsert da 36ª: 36 × 114 = 4.104 bytes, e a metade é 2.052', () => P.indexInsert(pager, root, key(37, 100)), () => shot(pager, root));
  t.expect('pageCount: duas páginas novas', () => pager.pageCount, 4);
  t.expect('página 3: as 18 primeiras, que chegam à metade', () => span(ids(pager, 3)), span(range(2, 19)));
  t.expect('a raiz: a entrada seguinte, e só ela', () => ids(pager, root), [20]);
  t.expect('página 4: o resto', () => span(ids(pager, 4)), span(range(21, 37)));
  t.expect('os filhos da raiz', () => readNode(pager, root).children, [3, 4]);
  t.do('indexInsert dos rowids de 38 a 56: a página 4 enche e se divide', () => {
    for (const i of range(38, 56)) P.indexInsert(pager, root, key(i, 100));
  }, () => shot(pager, root));
  t.expect('página 4: fica com a metade da esquerda', () => span(ids(pager, 4)), span(range(21, 38)));
  t.expect('a raiz', () => ids(pager, root), [20, 39]);
  t.expect('página 5, nova: a metade da direita', () => span(ids(pager, 5)), span(range(40, 56)));
  t.expect('os filhos da raiz', () => readNode(pager, root).children, [3, 4, 5]);
  t.expect('problemas', () => shape(pager, root, compareKeys).problems, []);
});

test('A metade é dos bytes, não das entradas', (t, P) => {
  // Uma chave de 901 letras, que vem antes de todas: 910 bytes com o ponteiro.
  const big: Value[] = ['a' + 'q'.repeat(900), 1];
  const { pager, root } = index(t, P, [big, ...range(2, 28).map(i => key(i, 100))], 'indexInsert de uma chave de 910 bytes e de 27 de 114, rowids de 2 a 28');
  t.expect('a raiz ainda é uma folha', () => readNode(pager, root).leaf, true);
  t.do('indexInsert de mais uma: 910 + 28 × 114 = 4.102 bytes, e a metade é 2.051', () => P.indexInsert(pager, root, key(29, 100)), () => shot(pager, root));
  t.expect('pageCount', () => pager.pageCount, 4);
  t.expect('página 3: a grande e 11 pequenas (2.164 bytes)', () => span(ids(pager, 3)), span(range(1, 12)));
  t.expect('a raiz', () => ids(pager, root), [13]);
  t.expect('página 4: as outras 16', () => span(ids(pager, 4)), span(range(14, 29)));
});

test('A página nova entra no pai logo depois da que se dividiu', (t, P) => {
  const { pager, root } = index(t, P, range(92, 127).reverse().map(i => key(i, 100)), 'indexInsert de 36 chaves, rowids de 127 a 92, do maior para o menor');
  t.expect('a raiz: [filhos, rowids]', () => [readNode(pager, root).children, ids(pager, root)], [[3, 4], [110]]);
  t.do('indexInsert dos rowids de 91 a 74: a página 3 enche e se divide', () => {
    for (const i of range(74, 91).reverse()) P.indexInsert(pager, root, key(i, 100));
  }, () => shot(pager, root));
  t.expect('página 3: fica com a metade da esquerda', () => span(ids(pager, 3)), span(range(74, 91)));
  t.expect('página 5, nova: a metade da direita', () => span(ids(pager, 5)), span(range(93, 109)));
  t.expect('a raiz: [filhos, rowids]', () => [readNode(pager, root).children, ids(pager, root)], [[3, 5, 4], [92, 110]]);
  t.expect('problemas', () => shape(pager, root, compareKeys).problems, []);
});

test('Cada entrada está em exatamente uma página', (t, P) => {
  const keys = shuffle(Array.from({ length: 150 }, (_, i) => key(i, 600)), seeded(14));
  const { pager, root } = index(t, P, keys, 'indexInsert de 150 chaves de uns 610 bytes, embaralhadas');
  const s = shape(pager, root, compareKeys);
  t.expect('problemas', () => s.problems, []);
  t.expect('profundidade das folhas', () => s.depths, [2]);
  t.expect('entradas, contando as páginas internas', () => s.keys.length, 150);
  t.expect('em ordem', () => s.keys.every((k, i) => k[1] === i), true);
  t.expect('toda página menos a 1 está no índice', () => s.pages, pager.pageCount - 1);
});

test('O cursor visita também as entradas internas', (t, P) => {
  const keys = shuffle(Array.from({ length: 150 }, (_, i) => key(i, 600)), seeded(15));
  const { pager, root } = index(t, P, keys, 'indexInsert de 150 chaves de uns 610 bytes, embaralhadas');
  const c = new P.IndexCursor(pager, root);
  let seen: Value[][] = [];
  t.do('percorre de first() em diante com next()', () => { seen = scan(c, 200); });
  t.expect('entradas vistas', () => seen.length, 150);
  t.expect('em ordem', () => seen.every((k, i) => k[1] === i), true);
  // Uma entrada guardada na raiz: seek tem de parar nela, e next tem de descer para a direita.
  const middle = readNode(pager, root).keys[0] as Value[];
  t.expect(`c.seek(${JSON.stringify(label(middle))}…)`, () => c.seek(middle), true);
  t.expect('c.key()[1]', () => c.key()[1], middle[1]);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.key()[1]', () => c.key()[1], (middle[1] as number) + 1);
});

test('Muitas entradas com o mesmo valor', (t, P) => {
  const random = seeded(19);
  const keys: Value[][] = shuffle(Array.from({ length: 210 }, (_, i): Value[] => [['ana', 'bia', 'caio'][i % 3] + ' ' + 'm'.repeat(60), i]), random);
  const { pager, root } = index(t, P, keys, 'indexInsert de 210 chaves: 3 valores, 70 rowids cada');
  const c = new P.IndexCursor(pager, root);
  const value = 'bia ' + 'm'.repeat(60);
  const rowids: number[] = [];
  t.do("seek(['bia …']), depois next() enquanto o valor for o mesmo", () => {
    for (let ok = c.seek([value]); ok && rowids.length < 700 && c.key()[0] === value; ok = c.next()) rowids.push(c.key()[1] as number);
  });
  t.expect('quantas', () => rowids.length, 70);
  t.expect('rowids em ordem', () => rowids.every((r, i) => r === 1 + 3 * i), true);
  t.expect('problemas', () => shape(pager, root, compareKeys).problems, []);
});

test('NULLs, números e texto num índice só', (t, P) => {
  const values: Value[] = [null, 'b', 3, -2.5, 'a', null, 10, 'B', 2 ** 40, ''];
  const keys = shuffle(values.map((v, i): Value[] => [v, i]), seeded(23));
  const { pager, root } = index(t, P, keys, 'indexInsert de 10 chaves de todos os tipos');
  const c = new P.IndexCursor(pager, root);
  t.expect('os valores em ordem', () => scan(c, 20).map(k => k[0]), [null, null, -2.5, 3, 10, 2 ** 40, '', 'B', 'a', 'b']);
});

test('Toda mudança chega ao disco', (t, P) => {
  const disk = new Disk();
  const keys = shuffle(Array.from({ length: 200 }, (_, i) => key(i, 100)), seeded(29));
  const { pager, root } = index(t, P, keys.slice(0, 100), 'com lugar para 4 páginas, indexInsert de 100 chaves', 4, disk);
  t.do('flush()', () => pager.flush());
  t.do('indexInsert de outras 100', () => {
    for (const k of keys.slice(100)) P.indexInsert(pager, root, k);
  }, () => shot(pager, root));
  t.do('flush()', () => pager.flush());
  let again!: Pager;
  t.do('again = new Pager(disk, 4)', () => { again = new P.Pager(disk, 4); }, () => shot(again, root));
  const s = shape(again, root, compareKeys);
  t.expect('problemas, lidos de novo', () => s.problems, []);
  t.expect('entradas, lidas de novo', () => s.keys.length, 200);
  t.expect('em ordem, lidas de novo', () => s.keys.every((k, i) => k[1] === i), true);
});

test('No fim de uma árvore com níveis, next() continua false', (t, P) => {
  const keys = Array.from({ length: 150 }, (_, i) => key(i, 600));
  const { pager, root } = index(t, P, keys, 'indexInsert de 150 chaves de uns 610 bytes');
  const c = new P.IndexCursor(pager, root);
  t.expect('chaves de first() com next()', () => scan(c, 200).length, 150);
  t.expect('c.next() de novo, duas vezes', () => [c.next(), c.next()], [false, false]);
  t.expect("c.seek(['z']), depois da última", () => c.seek(['z']), false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
});
