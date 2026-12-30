// Testes do cursor. As tabelas são montadas com o insertRow de referência (e o deleteRow, em
// dois testes), então só o cursor é seu.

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

// Uma tabela montada com o insertRow de referência: os rowids de `ids`, cada linha [texto, rowid * 3].
function table(t: TestContext, P: TestPieces, ids: number[], text: (id: number) => string, what: string): { pager: Pager; root: number } {
  const made = { pager: new P.Pager(new Disk(), 64), root: 0 };
  t.do(what, () => {
    const page = made.pager.allocate();
    page.init(PageKind.TABLE_LEAF);
    made.root = page.number;
    for (const id of ids) P.insertRow(made.pager, made.root, id, [text(id), id * 3]);
  }, () => shot(made.pager, made.root));
  return made;
}

const short = (id: number) => 'row ' + id + ' ' + 'x'.repeat(40);

// Rowids 10, 20, …, 3000 embaralhados: várias folhas debaixo de uma raiz.
function twoLevels(t: TestContext, P: TestPieces) {
  const ids = shuffle(Array.from({ length: 300 }, (_, i) => (i + 1) * 10), seeded(5));
  return table(t, P, ids, short, 'insere os rowids 10, 20, …, 3000 embaralhados');
}

// Os rowids que o cursor visita a partir de first(), com um limite caso next() nunca acabe.
function scan(c: Cursor, limit: number): number[] {
  const out: number[] = [];
  if (!c.first()) return out;
  out.push(c.rowid());
  while (out.length < limit && c.next()) out.push(c.rowid());
  return out;
}

test('Uma tabela vazia não tem linha onde parar', (t, P) => {
  const one = table(t, P, [1], short, 'uma tabela de uma linha');
  t.expect('first() na tabela de uma linha', () => new P.Cursor(one.pager, one.root).first(), true);
  const { pager, root } = table(t, P, [], short, 'uma tabela vazia');
  let c!: Cursor;
  t.do('c = new Cursor(pager, root)', () => { c = new P.Cursor(pager, root); });
  t.expect('c.first()', () => c.first(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.last()', () => c.last(), false);
  t.expect('c.seek(1)', () => c.seek(1), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
});

test('Um cursor novo não está em linha nenhuma', (t, P) => {
  const { pager, root } = table(t, P, [3, 1, 2], short, 'insere os rowids 3, 1, 2');
  let c!: Cursor;
  t.do('c = new Cursor(pager, root)', () => { c = new P.Cursor(pager, root); });
  t.expect('c.valid, antes de qualquer movimento', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 1);
});

test('Uma folha, na ordem do rowid', (t, P) => {
  const { pager, root } = table(t, P, [3, 1, 2], short, 'insere os rowids 3, 1, 2');
  const c = new P.Cursor(pager, root);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 1);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 2);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 3);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
});

test('record() decodifica a linha sob o cursor', (t, P) => {
  const { pager, root } = table(t, P, [], short, 'uma tabela vazia');
  t.do("insertRow(7, [null, -2.5, 'ação', 2 ** 40])", () => P.insertRow(pager, root, 7, [null, -2.5, 'ação', 2 ** 40]), () => shot(pager, root));
  t.do("insertRow(8, [])", () => P.insertRow(pager, root, 8, []), () => shot(pager, root));
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(7)', () => c.seek(7), true);
  t.expect('c.record()', () => c.record(), [null, -2.5, 'ação', 2 ** 40]);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.record()', () => c.record(), []);
});

test('next() passa por todas as folhas', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  let seen: number[] = [];
  t.do('percorre de first() em diante com next()', () => { seen = scan(c, 400); });
  t.expect('rowids vistos', () => span(seen), span(shape(pager, root).keys));
  t.expect('todos, em ordem', () => seen.join(',') === shape(pager, root).keys.join(','), true);
  t.expect('c.valid no fim', () => c.valid, false);
});

test('last() desce pela borda da direita', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 3000);
  t.expect('c.record()', () => c.record(), [short(3000), 9000]);
  t.expect('c.next()', () => c.next(), false);
});

test('seek() acha um rowid exato', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  for (const id of [10, 1230, 2990, 3000]) {
    t.expect(`c.seek(${id})`, () => c.seek(id), true);
    t.expect('c.rowid()', () => c.rowid(), id);
  }
  t.expect('c.record()', () => c.record(), [short(3000), 9000]);
});

test('seek() acha a linha cujo rowid é uma chave da página interna', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  // A chave é o maior rowid do filho da esquerda: a linha está ali, e não na folha seguinte.
  const c = new P.Cursor(pager, root);
  for (const edge of readNode(pager, root).keys.slice(0, 3)) {
    t.expect(`c.seek(${edge})`, () => c.seek(edge), true);
    t.expect('c.rowid()', () => c.rowid(), edge);
    t.expect('c.next()', () => c.next(), true);
    t.expect('c.rowid()', () => c.rowid(), edge + 10);
  }
});

test('seek() de um rowid que não existe para no seguinte', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(0)', () => c.seek(0), false);
  t.expect('c.rowid()', () => c.rowid(), 10);
  t.expect('c.seek(1234)', () => c.seek(1234), false);
  t.expect('c.valid', () => c.valid, true);
  t.expect('c.rowid()', () => c.rowid(), 1240);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 1250);
});

test('seek() depois da última linha de uma folha segue para a próxima folha', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  // A primeira chave da raiz é o maior rowid da primeira folha. Removida essa linha, a chave
  // fica: um seek por ela termina depois da última linha da primeira folha.
  const edge = readNode(pager, root).keys[0];
  t.do(`deleteRow(${edge}) com a referência`, () => P.deleteRow(pager, root, edge), () => shot(pager, root));
  const c = new P.Cursor(pager, root);
  t.expect(`c.seek(${edge})`, () => c.seek(edge), false);
  t.expect('c.valid', () => c.valid, true);
  t.expect('c.rowid()', () => c.rowid(), edge + 10);
  t.expect(`c.seek(${edge - 5})`, () => c.seek(edge - 5), false);
  t.expect('c.rowid()', () => c.rowid(), edge + 10);
  t.expect(`c.seek(${edge - 10})`, () => c.seek(edge - 10), true);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), edge + 10);
});

test('seek() depois do fim da tabela', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(3001)', () => c.seek(3001), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.next() de novo', () => c.next(), false);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 10);
});

test('Cada movimento recomeça da raiz', (t, P) => {
  const { pager, root } = twoLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('c.seek(1230)', () => c.seek(1230), true);
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 3000);
  t.expect('c.next()', () => c.next(), false);
  t.expect('c.valid', () => c.valid, false);
  t.expect('c.last() de novo', () => c.last(), true);
  t.expect('c.first()', () => c.first(), true);
  t.expect('c.rowid()', () => c.rowid(), 10);
  let seen: number[] = [];
  t.do('next() até o fim', () => { seen = [c.rowid()]; while (seen.length < 400 && c.next()) seen.push(c.rowid()); });
  t.expect('rowids vistos', () => span(seen), span(shape(pager, root).keys));
  t.expect('c.seek(20)', () => c.seek(20), true);
  t.expect('c.next()', () => c.next(), true);
  t.expect('c.rowid()', () => c.rowid(), 30);
});

test('Uma linha posta depois do new Cursor aparece no movimento seguinte', (t, P) => {
  const { pager, root } = table(t, P, [10, 20], short, 'insere os rowids 10 e 20');
  let c!: Cursor;
  t.do('c = new Cursor(pager, root)', () => { c = new P.Cursor(pager, root); });
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 20);
  t.do('insertRow(30)', () => P.insertRow(pager, root, 30, [short(30), 90]), () => shot(pager, root));
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 30);
});

test('Três níveis de profundidade', (t, P) => {
  const { pager, root, ids } = threeLevels(t, P);
  const c = new P.Cursor(pager, root);
  t.expect('profundidade das folhas', () => shape(pager, root).depths, [2]);
  let seen: number[] = [];
  t.do('percorre de first() em diante com next()', () => { seen = scan(c, 500); });
  t.expect('rowids vistos', () => span(seen), span(ids));
  t.expect('todos, em ordem', () => seen.join(',') === ids.join(','), true);
  t.expect('c.seek(200e12 + 1)', () => c.seek(200e12 + 1), false);
  t.expect('c.rowid()', () => c.rowid(), 201e12);
  t.expect('c.record()', () => c.record(), ['y'.repeat(2100), 201e12]);
  t.expect('c.last()', () => c.last(), true);
  t.expect('c.rowid()', () => c.rowid(), 400e12);
});

test('Uma tabela com buracos deixados por remoções', (t, P) => {
  const ids = shuffle(Array.from({ length: 600 }, (_, i) => i + 1), seeded(3));
  const { pager, root } = table(t, P, ids, short, 'insere os rowids de 1 a 600 embaralhados');
  t.do('remove os rowids de 101 a 400 e os múltiplos de 7', () => {
    for (let id = 1; id <= 600; id++) if ((id > 100 && id <= 400) || id % 7 === 0) P.deleteRow(pager, root, id);
  }, () => shot(pager, root));
  const left = Array.from({ length: 600 }, (_, i) => i + 1).filter(id => !((id > 100 && id <= 400) || id % 7 === 0));
  const c = new P.Cursor(pager, root);
  let seen: number[] = [];
  t.do('percorre de first() em diante com next()', () => { seen = scan(c, 700); });
  t.expect('rowids vistos', () => span(seen), span(left));
  t.expect('todos, em ordem', () => seen.join(',') === left.join(','), true);
  t.expect('c.seek(150)', () => c.seek(150), false);
  t.expect('c.rowid()', () => c.rowid(), 401);
  t.expect('c.seek(98)', () => c.seek(98), false);
  t.expect('c.rowid()', () => c.rowid(), 99);
});
