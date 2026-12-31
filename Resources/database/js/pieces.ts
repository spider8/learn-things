/* The pocket database's reference pieces, in SQLite's file format. Each snippet between two
   "Checkpoint N" markers is the solution of a checkpoint, and the app shows only that snippet. The
   comments inside the snippets come in en/pt pairs: the app keeps only the one in the learner's
   language. */

/* ---------- Checkpoint 1 ---------- */

// en: A varint stores an integer from 0 to 2^53 - 1 in 1 to 8 bytes, 7 bits per byte, the most
// en: significant first. The high bit of each byte says whether another byte follows.
// pt: Uma varint guarda um inteiro de 0 a 2^53 - 1 em 1 a 8 bytes, 7 bits por byte, os mais
// pt: significativos primeiro. O bit alto de cada byte diz se vem outro byte depois.

function varintLength(value: number): number {
  let length = 1;
  while (value >= 128) {
    value = Math.floor(value / 128);
    length++;
  }
  return length;
}

function putVarint(buffer: Uint8Array, at: number, value: number): number {
  if (!Number.isSafeInteger(value) || value < 0) {
    throw new RangeError(`putVarint: ${value} is not an integer from 0 to 2^53 - 1`);
  }
  const length = varintLength(value);
  for (let i = length - 1; i >= 0; i--) {
    const low7 = value % 128;
    // en: Every byte but the last has the high bit set.
    // pt: Todo byte menos o último leva o bit alto ligado.
    buffer[at + i] = i === length - 1 ? low7 : low7 | 128;
    value = Math.floor(value / 128);
  }
  return length;
}

function getVarint(buffer: Uint8Array, at: number): { value: number; size: number } {
  let value = 0;
  for (let i = 0; i < 8; i++) {
    const byte = buffer[at + i];
    if (byte === undefined) throw new RangeError(`getVarint: the varint at ${at} runs past the end`);
    // en: Multiplying, not shifting: << only works on 32 bits in JavaScript.
    // pt: Multiplicar, e não deslocar: << só trabalha com 32 bits em JavaScript.
    value = value * 128 + (byte & 127);
    if (byte < 128) {
      // en: Eight bytes carry 56 bits, three more than a number holds exactly.
      // pt: Oito bytes levam 56 bits, três a mais do que um número guarda sem erro.
      if (value > Number.MAX_SAFE_INTEGER) throw new RangeError(`getVarint: the varint at ${at} is larger than 2^53 - 1`);
      return { value, size: i + 1 };
    }
  }
  throw new RangeError(`getVarint: the varint at ${at} has 9 bytes, more than 2^53 - 1 needs`);
}

/* ---------- Checkpoint 2 ---------- */

// en: A record is a row in bytes: a header with the size of the header and one serial type per
// en: value, then the values themselves, with nothing in between.
// pt: Um registro é uma linha em bytes: um cabeçalho com o tamanho do cabeçalho e um tipo serial
// pt: por valor, depois os próprios valores, sem nada entre eles.

// en: The bytes of each integer serial type, 1 to 6.
// pt: Os bytes de cada tipo serial inteiro, de 1 a 6.
var INTEGER_SIZES = [0, 1, 2, 3, 4, 6, 8];

function serialType(value: Value): number {
  if (value === null) return 0;
  if (typeof value === 'string') return 13 + 2 * utf8Encode(value).length;
  if (!Number.isSafeInteger(value)) return 7;
  if (value === 0) return 8;
  if (value === 1) return 9;
  for (let type = 1; type <= 5; type++) {
    const limit = 2 ** (8 * INTEGER_SIZES[type] - 1);
    if (value >= -limit && value < limit) return type;
  }
  return 6;
}

function serialSize(type: number): number {
  if (type >= 1 && type <= 6) return INTEGER_SIZES[type];
  if (type === 7) return 8;
  if (type >= 12) return Math.floor((type - 12) / 2);
  return 0;
}

function encodeRecord(values: Value[]): Uint8Array {
  const types = values.map(serialType);
  const typesSize = types.reduce((sum, t) => sum + varintLength(t), 0);
  // en: The header size counts itself, and its own varint can push it to one more byte.
  // pt: O tamanho do cabeçalho conta a si mesmo, e a varint dele pode passar a ocupar um byte a mais.
  let headerSize = typesSize + 1;
  if (varintLength(headerSize) > 1) headerSize = typesSize + varintLength(typesSize + 2);
  const bodySize = types.reduce((sum, t) => sum + serialSize(t), 0);

  const out = new Uint8Array(headerSize + bodySize);
  const view = new DataView(out.buffer);
  let h = putVarint(out, 0, headerSize);
  let b = headerSize;
  values.forEach((value, i) => {
    const type = types[i];
    h += putVarint(out, h, type);
    if (type === 7) view.setFloat64(b, value as number);
    else if (type >= 13) out.set(utf8Encode(value as string), b);
    else if (type >= 1 && type <= 6) writeInteger(view, b, value as number, INTEGER_SIZES[type]);
    b += serialSize(type);
  });
  return out;
}

// en: Big-endian two's complement in `size` bytes, byte by byte, because the value can go past 32 bits.
// pt: Complemento de dois em big-endian, em `size` bytes, um byte por vez, porque o valor pode passar de 32 bits.
function writeInteger(view: DataView, at: number, value: number, size: number): void {
  if (size === 8) {
    const high = Math.floor(value / 2 ** 32);
    view.setInt32(at, high);
    view.setUint32(at + 4, value - high * 2 ** 32);
    return;
  }
  let v = value < 0 ? 2 ** (8 * size) + value : value;
  for (let i = size - 1; i >= 0; i--) {
    view.setUint8(at + i, v % 256);
    v = Math.floor(v / 256);
  }
}

function readInteger(view: DataView, at: number, size: number): number {
  if (size === 8) {
    const value = view.getInt32(at) * 2 ** 32 + view.getUint32(at + 4);
    if (!Number.isSafeInteger(value)) throw new RangeError('decodeRecord: integer beyond 2^53');
    return value;
  }
  let v = 0;
  for (let i = 0; i < size; i++) v = v * 256 + view.getUint8(at + i);
  // en: The high bit of the first byte is the sign.
  // pt: O bit alto do primeiro byte é o sinal.
  return view.getUint8(at) >= 128 ? v - 2 ** (8 * size) : v;
}

function decodeRecord(bytes: Uint8Array): Value[] {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const { value: headerSize, size } = getVarint(bytes, 0);
  const values: Value[] = [];
  let h = size;
  let b = headerSize;
  while (h < headerSize) {
    const { value: type, size: typeSize } = getVarint(bytes, h);
    h += typeSize;
    const length = serialSize(type);
    if (b + length > bytes.length) throw new RangeError(`decodeRecord: value ${values.length} runs past the end`);
    if (type === 0) values.push(null);
    else if (type === 7) values.push(view.getFloat64(b));
    else if (type === 8) values.push(0);
    else if (type === 9) values.push(1);
    else if (type >= 13 && type % 2 === 1) values.push(utf8Decode(bytes.subarray(b, b + length)));
    else if (type >= 1 && type <= 6) values.push(readInteger(view, b, length));
    else throw new RangeError(`decodeRecord: serial type ${type} is not supported`);
    b += length;
  }
  return values;
}

/* ---------- Checkpoint 3 ---------- */

// en: A b-tree page. The header comes first (after the 100-byte file header on page 1), then the
// en: array of 2-byte cell pointers, which grows forward. The cells live at the end of the page
// en: and grow backward. What is between the two is free space.
// pt: Uma página de b-tree. O cabeçalho vem primeiro (depois dos 100 bytes do cabeçalho do
// pt: arquivo, na página 1), depois o vetor de ponteiros de 2 bytes para as células, que cresce
// pt: para a frente. As células moram no fim da página e crescem para trás. O que fica entre os
// pt: dois é espaço livre.

var PageKind = { TABLE_INTERIOR: 5, TABLE_LEAF: 13, INDEX_INTERIOR: 2, INDEX_LEAF: 10 };

class Page {
  readonly number: number;
  readonly data: Uint8Array;
  // en: Where the page header starts: 100 on page 1, 0 on all others.
  // pt: Onde começa o cabeçalho da página: 100 na página 1, 0 em todas as outras.
  readonly start: number;

  constructor(number: number, data: Uint8Array) {
    this.number = number;
    this.data = data;
    this.start = number === 1 ? Header.SIZE : 0;
  }

  init(kind: number): void {
    this.data.fill(0, this.start);
    this.data[this.start] = kind;
    putU16(this.data, this.start + 5, PAGE_SIZE);
  }

  get kind(): number {
    return this.data[this.start];
  }

  get isLeaf(): boolean {
    return this.kind === PageKind.TABLE_LEAF || this.kind === PageKind.INDEX_LEAF;
  }

  get isTable(): boolean {
    return this.kind === PageKind.TABLE_LEAF || this.kind === PageKind.TABLE_INTERIOR;
  }

  get headerSize(): number {
    return this.isLeaf ? 8 : 12;
  }

  get cellCount(): number {
    return getU16(this.data, this.start + 3);
  }

  get rightChild(): number {
    return getU32(this.data, this.start + 8);
  }

  set rightChild(page: number) {
    putU32(this.data, this.start + 8, page);
  }

  // en: The first byte of the cell area. 0 means 65536 in the format; with 4 KB pages it never happens.
  // pt: O primeiro byte da área das células. 0 quer dizer 65536 no formato; com páginas de 4 KB não acontece.
  private get contentStart(): number {
    return getU16(this.data, this.start + 5);
  }

  private pointerAt(i: number): number {
    return this.start + this.headerSize + 2 * i;
  }

  freeSpace(): number {
    return this.contentStart - this.pointerAt(this.cellCount);
  }

  cell(i: number): Uint8Array {
    if (i < 0 || i >= this.cellCount) throw new RangeError(`cell(${i}): page ${this.number} has ${this.cellCount} cells`);
    const offset = getU16(this.data, this.pointerAt(i));
    return this.data.subarray(offset, offset + this.cellSize(offset));
  }

  // en: How many bytes the cell takes depends on the kind of page.
  // pt: Quantos bytes a célula ocupa depende do tipo da página.
  private cellSize(offset: number): number {
    switch (this.kind) {
      case PageKind.TABLE_LEAF: {
        const payload = getVarint(this.data, offset);
        const rowid = getVarint(this.data, offset + payload.size);
        return payload.size + rowid.size + payload.value;
      }
      case PageKind.TABLE_INTERIOR:
        return 4 + getVarint(this.data, offset + 4).size;
      case PageKind.INDEX_LEAF: {
        const payload = getVarint(this.data, offset);
        return payload.size + payload.value;
      }
      case PageKind.INDEX_INTERIOR: {
        const payload = getVarint(this.data, offset + 4);
        return 4 + payload.size + payload.value;
      }
      default:
        throw new Error(`page ${this.number} is not a b-tree page (kind ${this.kind})`);
    }
  }

  insertCell(i: number, cell: Uint8Array): boolean {
    if (i < 0 || i > this.cellCount) throw new RangeError(`insertCell(${i}): page ${this.number} has ${this.cellCount} cells`);
    // en: The cell and its pointer must fit in the free space.
    // pt: A célula e o ponteiro dela precisam caber no espaço livre.
    if (cell.length + 2 > this.freeSpace()) return false;
    const offset = this.contentStart - cell.length;
    this.data.set(cell, offset);
    const at = this.pointerAt(i);
    this.data.copyWithin(at + 2, at, this.pointerAt(this.cellCount));
    putU16(this.data, at, offset);
    putU16(this.data, this.start + 5, offset);
    putU16(this.data, this.start + 3, this.cellCount + 1);
    return true;
  }

  removeCell(i: number): void {
    if (i < 0 || i >= this.cellCount) throw new RangeError(`removeCell(${i}): page ${this.number} has ${this.cellCount} cells`);
    const cells = this.cells();
    cells.splice(i, 1);
    this.rewrite(cells);
  }

  cells(): Uint8Array[] {
    const out: Uint8Array[] = [];
    for (let i = 0; i < this.cellCount; i++) out.push(this.cell(i).slice());
    return out;
  }

  // en: Writes the cells again from the end of the page, with no gaps: the free space is all in one piece.
  // pt: Escreve as células de novo a partir do fim da página, sem buracos: o espaço livre fica todo num pedaço só.
  rewrite(cells: Uint8Array[]): void {
    const kind = this.kind;
    const right = this.isLeaf ? 0 : this.rightChild;
    this.init(kind);
    if (right) this.rightChild = right;
    cells.forEach((cell, i) => {
      if (!this.insertCell(i, cell)) throw new RangeError(`rewrite: the cells do not fit in page ${this.number}`);
    });
  }
}

/* ---------- Checkpoint 4 ---------- */

// en: The pager keeps a few pages in memory. A page that changed stays in memory until flush():
// en: only clean pages leave when the cache is full, the least recently used first.
// pt: O pager guarda algumas páginas na memória. Uma página que mudou fica na memória até o
// pt: flush(): quando o cache enche, só saem páginas limpas, a usada há mais tempo primeiro.

class Pager {
  readonly disk: Disk;
  readonly capacity: number;
  // en: A Map remembers insertion order: the first key is the least recently used.
  // pt: Um Map lembra a ordem de inserção: a primeira chave é a usada há mais tempo.
  private cache = new Map<number, Page>();
  private dirtyPages = new Set<number>();
  private count: number;

  constructor(disk: Disk, capacity: number) {
    this.disk = disk;
    this.capacity = capacity;
    if (disk.pageCount() === 0) disk.write(1, newFirstPage());
    this.count = disk.pageCount();
  }

  get pageCount(): number {
    return this.count;
  }

  page(n: number): Page {
    if (n < 1 || n > this.count) throw new RangeError(`page(${n}): the database has ${this.count} pages`);
    const cached = this.cache.get(n);
    if (cached) {
      this.cache.delete(n);
      this.cache.set(n, cached);
      trace('hit', { page: n });
      return cached;
    }
    trace('miss', { page: n });
    const page = new Page(n, this.disk.read(n));
    this.remember(page);
    return page;
  }

  markDirty(page: Page): void {
    // en: The page may have left the cache since it was read; it comes back.
    // pt: A página pode ter saído do cache desde que foi lida; ela volta.
    if (this.cache.get(page.number) !== page) {
      this.cache.delete(page.number);
      this.remember(page);
    }
    this.dirtyPages.add(page.number);
  }

  isDirty(n: number): boolean {
    return this.dirtyPages.has(n);
  }

  cachedPages(): number[] {
    return [...this.cache.keys()];
  }

  private remember(page: Page): void {
    this.cache.set(page.number, page);
    for (const n of this.cache.keys()) {
      if (this.cache.size <= this.capacity) break;
      if (this.dirtyPages.has(n) || n === page.number) continue;
      this.cache.delete(n);
      trace('evict', { page: n });
    }
  }

  flush(): void {
    if (this.dirtyPages.size === 0) return;
    const first = this.page(1);
    const header = first.data;
    const changes = getU32(header, Header.CHANGE_COUNTER) + 1;
    putU32(header, Header.CHANGE_COUNTER, changes);
    putU32(header, Header.VERSION_VALID_FOR, changes);
    putU32(header, Header.PAGE_COUNT, this.count);
    this.dirtyPages.add(1);
    // en: In page order: the file grows one page at a time.
    // pt: Na ordem das páginas: o arquivo cresce uma página por vez.
    for (const n of [...this.dirtyPages].sort((a, b) => a - b)) {
      this.disk.write(n, this.cache.get(n)!.data);
    }
    this.dirtyPages.clear();
  }

  // en: The free list: trunk pages chained from the file header. A trunk keeps the next trunk in
  // en: bytes 0-3, the number of leaves in 4-7 and the leaf page numbers after that.
  // pt: A lista de livres: páginas-tronco encadeadas a partir do cabeçalho do arquivo. Um tronco
  // pt: guarda o próximo tronco nos bytes 0-3, quantas folhas tem nos 4-7 e os números delas depois.
  allocate(): Page {
    // en: The same object until the end: reading the trunk may push page 1 out of the cache.
    // pt: O mesmo objeto até o fim: ler o tronco pode tirar a página 1 do cache.
    const first = this.page(1);
    const header = first.data;
    const trunkNumber = getU32(header, Header.FIRST_FREELIST_TRUNK);
    let n: number;
    if (trunkNumber !== 0) {
      const trunk = this.page(trunkNumber);
      const leaves = getU32(trunk.data, 4);
      if (leaves > 0) {
        n = getU32(trunk.data, 8 + 4 * (leaves - 1));
        putU32(trunk.data, 4, leaves - 1);
        this.markDirty(trunk);
      } else {
        n = trunkNumber;
        putU32(header, Header.FIRST_FREELIST_TRUNK, getU32(trunk.data, 0));
      }
      putU32(header, Header.FREELIST_COUNT, getU32(header, Header.FREELIST_COUNT) - 1);
      this.markDirty(first);
    } else {
      n = ++this.count;
    }
    const page = new Page(n, new Uint8Array(PAGE_SIZE));
    this.cache.delete(n);
    this.remember(page);
    this.markDirty(page);
    trace('allocate', { page: n });
    return page;
  }

  free(n: number): void {
    if (n <= 1 || n > this.count) throw new RangeError(`free(${n}): not a page that can be freed`);
    const first = this.page(1);
    const trunkNumber = getU32(first.data, Header.FIRST_FREELIST_TRUNK);
    // en: SQLite never fills the last 6 slots of a trunk, for compatibility with old versions.
    // pt: O SQLite nunca enche as 6 últimas vagas de um tronco, por compatibilidade com versões antigas.
    const maxLeaves = PAGE_SIZE / 4 - 8;
    const trunk = trunkNumber !== 0 ? this.page(trunkNumber) : null;
    // en: The freed page starts over blank, without being read from the disk.
    // pt: A página liberada recomeça em branco, sem ser lida do disco.
    const freed = new Page(n, new Uint8Array(PAGE_SIZE));
    this.cache.delete(n);
    this.remember(freed);
    this.markDirty(freed);
    if (trunk && getU32(trunk.data, 4) < maxLeaves) {
      const leaves = getU32(trunk.data, 4);
      putU32(trunk.data, 8 + 4 * leaves, n);
      putU32(trunk.data, 4, leaves + 1);
      this.markDirty(trunk);
    } else {
      putU32(freed.data, 0, trunkNumber);
      putU32(first.data, Header.FIRST_FREELIST_TRUNK, n);
    }
    putU32(first.data, Header.FREELIST_COUNT, getU32(first.data, Header.FREELIST_COUNT) + 1);
    this.markDirty(first);
    trace('free', { page: n });
  }
}

/* ---------- Checkpoint 5 ---------- */

// en: A cursor walks a table b-tree in rowid order. It keeps the path from the root to the
// en: current leaf: one page and one position per level.
// pt: Um cursor percorre a b-tree de uma tabela na ordem do rowid. Ele guarda o caminho da raiz
// pt: até a folha atual: uma página e uma posição por nível.

// en: Interior cell: the left child (4 bytes), then a key (varint): no rowid in it is above the key.
// pt: Célula interna: o filho da esquerda (4 bytes), depois uma chave (varint): nenhum rowid nele passa dela.
function interiorKey(cell: Uint8Array): number {
  return getVarint(cell, 4).value;
}

function interiorChild(cell: Uint8Array): number {
  return getU32(cell, 0);
}

// en: Leaf cell: the payload size, the rowid, then the record.
// pt: Célula de folha: o tamanho do payload, o rowid, depois o registro.
function leafRowid(cell: Uint8Array): number {
  const payload = getVarint(cell, 0);
  return getVarint(cell, payload.size).value;
}

function leafRecord(cell: Uint8Array): Uint8Array {
  const payload = getVarint(cell, 0);
  const rowid = getVarint(cell, payload.size);
  return cell.subarray(payload.size + rowid.size, payload.size + rowid.size + payload.value);
}

interface PathStep {
  page: Page;
  index: number;
}

// en: The path from the root to the leaf where `rowid` is or would be. At each interior page, the
// en: first cell whose key is >= rowid, or the right child; at the leaf, the first cell >= rowid,
// en: which may be one past the last.
// pt: O caminho da raiz até a folha onde `rowid` está ou estaria. Em cada página interna, a
// pt: primeira célula com chave >= rowid, ou o filho da direita; na folha, a primeira célula >=
// pt: rowid, que pode ser uma depois da última.
function findLeaf(pager: Pager, root: number, rowid: number): PathStep[] {
  const path: PathStep[] = [];
  let n = root;
  for (;;) {
    const page = pager.page(n);
    let i = 0;
    const key = page.isLeaf ? leafRowid : interiorKey;
    while (i < page.cellCount && key(page.cell(i)) < rowid) i++;
    path.push({ page, index: i });
    if (page.isLeaf) return path;
    n = i < page.cellCount ? interiorChild(page.cell(i)) : page.rightChild;
  }
}

class Cursor {
  readonly pager: Pager;
  readonly root: number;
  private path: PathStep[] = [];

  constructor(pager: Pager, root: number) {
    this.pager = pager;
    this.root = root;
  }

  get valid(): boolean {
    const leaf = this.path[this.path.length - 1];
    return leaf !== undefined && leaf.index < leaf.page.cellCount;
  }

  // en: The child to follow at an interior position: a cell's left child, or the right child past the last cell.
  // pt: O filho a seguir numa posição interna: o filho da esquerda de uma célula, ou o da direita depois da última.
  private childAt(step: PathStep): number {
    return step.index < step.page.cellCount ? interiorChild(step.page.cell(step.index)) : step.page.rightChild;
  }

  private descend(n: number, pick: (page: Page) => number): void {
    for (;;) {
      const page = this.pager.page(n);
      const step = { page, index: pick(page) };
      this.path.push(step);
      if (page.isLeaf) return;
      n = this.childAt(step);
    }
  }

  first(): boolean {
    this.path = [];
    this.descend(this.root, () => 0);
    return this.valid;
  }

  last(): boolean {
    this.path = [];
    this.descend(this.root, page => (page.isLeaf ? Math.max(page.cellCount - 1, 0) : page.cellCount));
    return this.valid;
  }

  // en: Stops at the first row whose rowid is >= target. True when it is exactly target.
  // pt: Para na primeira linha com rowid >= target. Verdadeiro quando é exatamente target.
  seek(target: number): boolean {
    this.path = findLeaf(this.pager, this.root, target);
    // en: Past the end of this leaf, the row is the first of the next one.
    // pt: Depois do fim desta folha, a linha é a primeira da seguinte.
    if (!this.valid) this.next();
    return this.valid && this.rowid() === target;
  }

  next(): boolean {
    const leaf = this.path[this.path.length - 1];
    if (!leaf) return false;
    if (leaf.index < leaf.page.cellCount) leaf.index++;
    while (!this.valid) {
      // en: The leaf is over: go up to the first ancestor with a child further right.
      // pt: A folha acabou: suba até o primeiro ancestral com um filho mais à direita.
      let level = this.path.length - 2;
      while (level >= 0 && this.path[level].index >= this.path[level].page.cellCount) level--;
      if (level < 0) {
        this.path = [];
        return false;
      }
      this.path.length = level + 1;
      this.path[level].index++;
      this.descend(this.childAt(this.path[level]), () => 0);
    }
    return true;
  }

  rowid(): number {
    const leaf = this.path[this.path.length - 1];
    return leafRowid(leaf.page.cell(leaf.index));
  }

  record(): Value[] {
    const leaf = this.path[this.path.length - 1];
    return decodeRecord(leafRecord(leaf.page.cell(leaf.index)));
  }
}

/* ---------- Checkpoint 6 ---------- */

// en: Inserting goes down to the leaf where the rowid belongs. When the cell does not fit, the
// en: page splits, almost always in two, and the parent gets a cell for each new page, which may
// en: split the parent too.
// pt: Inserir desce até a folha onde o rowid deve ficar. Quando a célula não cabe, a página se
// pt: divide, quase sempre em duas, e o pai ganha uma célula por página nova, o que pode dividir o
// pt: pai também.

function leafCell(rowid: number, record: Uint8Array): Uint8Array {
  const cell = new Uint8Array(varintLength(record.length) + varintLength(rowid) + record.length);
  let at = putVarint(cell, 0, record.length);
  at += putVarint(cell, at, rowid);
  cell.set(record, at);
  return cell;
}

function interiorCell(child: number, key: number): Uint8Array {
  const cell = new Uint8Array(4 + varintLength(key));
  putU32(cell, 0, child);
  putVarint(cell, 4, key);
  return cell;
}

// en: Where the cells split: the first index of the right half, by bytes and not by count.
// pt: Onde as células se dividem: o primeiro índice da metade da direita, por bytes e não por quantidade.
function splitPoint(cells: Uint8Array[]): number {
  const total = cells.reduce((sum, c) => sum + c.length + 2, 0);
  let left = 0;
  for (let i = 0; i < cells.length - 1; i++) {
    left += cells[i].length + 2;
    if (left >= total / 2) return i + 1;
  }
  return cells.length - 1;
}

function insertRow(pager: Pager, root: number, rowid: number, values: Value[]): void {
  const record = encodeRecord(values);
  // en: A row must fit in a page; the real SQLite would spill the rest to overflow pages.
  // pt: A linha precisa caber numa página; o SQLite de verdade jogaria o resto em páginas de overflow.
  if (leafCell(rowid, record).length > PAGE_SIZE - 35) throw new RangeError('insertRow: row too large for one page');
  const path = findLeaf(pager, root, rowid);
  const leaf = path[path.length - 1];
  if (leaf.index < leaf.page.cellCount && leafRowid(leaf.page.cell(leaf.index)) === rowid) {
    throw new Error(`UNIQUE constraint failed: rowid ${rowid}`);
  }
  pager.markDirty(leaf.page);
  if (leaf.page.insertCell(leaf.index, leafCell(rowid, record))) return;

  const cells = leaf.page.cells();
  cells.splice(leaf.index, 0, leafCell(rowid, record));
  split(pager, path, path.length - 1, cells);
}

// en: The page at path[level] must hold `cells` and they do not fit. The first part stays where
// en: it is, the rest goes to new pages, and the parent learns about the new pages.
// pt: A página em path[level] precisa guardar `cells` e elas não cabem. A primeira parte fica onde
// pt: está, o resto vai para páginas novas, e o pai fica sabendo das páginas novas.
function split(pager: Pager, path: PathStep[], level: number, cells: Uint8Array[]): void {
  const page = path[level].page;
  const leaf = page.isLeaf;
  const kind = page.kind;
  // en: Each part with its right child (0 in a leaf), and the key that separates it from the next.
  // pt: Cada parte com o filho da direita (0 numa folha), e a chave que a separa da seguinte.
  const parts: { cells: Uint8Array[]; right: number }[] = [];
  const dividers: number[] = [];
  if (leaf) {
    for (const group of leafGroups(cells)) parts.push({ cells: group, right: 0 });
    for (const part of parts.slice(0, -1)) dividers.push(leafRowid(part.cells[part.cells.length - 1]));
  } else {
    // en: In an interior page the middle cell goes up: its child becomes the right child of the left half.
    // pt: Numa página interna a célula do meio sobe: o filho dela vira o filho da direita da metade da esquerda.
    const at = splitPoint(cells);
    const middle = cells[at];
    parts.push({ cells: cells.slice(0, at), right: interiorChild(middle) });
    parts.push({ cells: cells.slice(at + 1), right: page.rightChild });
    dividers.push(interiorKey(middle));
  }

  if (level === 0) {
    // en: The root keeps its page number: every part moves to a new page and the root points to them.
    // en: A cell too large for page 1, which has 100 bytes less, makes a single part: a root with no
    // en: cells and only a right child, as in SQLite.
    // pt: A raiz guarda o número da página: cada parte vai para uma página nova e a raiz aponta para elas.
    // pt: Uma célula grande demais para a página 1, que tem 100 bytes a menos, dá uma parte só: uma raiz
    // pt: sem células, só com o filho da direita, como no SQLite.
    const pages = parts.map(part => fill(pager.allocate(), kind, part.cells, part.right));
    const pointers = pages.slice(0, -1).map((p, i) => interiorCell(p.number, dividers[i]));
    fill(page, leaf ? PageKind.TABLE_INTERIOR : kind, pointers, pages[pages.length - 1].number);
    trace('split', { page: page.number, into: pages.map(p => p.number), root: true });
    return;
  }

  const siblings = parts.slice(1).map(part => fill(pager.allocate(), kind, part.cells, part.right));
  fill(page, kind, parts[0].cells, parts[0].right);
  const pages = [page, ...siblings];
  trace('split', { page: page.number, into: pages.map(p => p.number) });

  // en: In the parent, what pointed to `page` now points to the last new page, and new cells
  // en: before it point to the others, each with its divider.
  // pt: No pai, o que apontava para `page` passa a apontar para a última página nova, e células
  // pt: novas antes dela apontam para as outras, cada uma com o seu divisor.
  const parent = path[level - 1];
  pager.markDirty(parent.page);
  const parentCells = parent.page.cells();
  const last = pages[pages.length - 1].number;
  if (parent.index < parentCells.length) {
    parentCells[parent.index] = interiorCell(last, interiorKey(parentCells[parent.index]));
  } else {
    parent.page.rightChild = last;
  }
  parentCells.splice(parent.index, 0, ...pages.slice(0, -1).map((p, i) => interiorCell(p.number, dividers[i])));
  if (fits(parent.page, parentCells)) {
    parent.page.rewrite(parentCells);
  } else {
    split(pager, path, level - 1, parentCells);
  }
}

// en: The cells of a leaf in two halves by bytes. When one half still does not fit, as with a big
// en: row between small ones, they go in order into as many pages as needed.
// pt: As células de uma folha em duas metades por bytes. Quando uma metade ainda não cabe, como
// pt: uma linha grande entre pequenas, elas vão em ordem para quantas páginas forem precisas.
function leafGroups(cells: Uint8Array[]): Uint8Array[][] {
  const room = PAGE_SIZE - 8;
  const size = (group: Uint8Array[]) => group.reduce((sum, c) => sum + c.length + 2, 0);
  const at = splitPoint(cells);
  const halves = [cells.slice(0, at), cells.slice(at)].filter(half => half.length > 0);
  if (halves.every(half => size(half) <= room)) return halves;
  const groups: Uint8Array[][] = [[]];
  let used = 0;
  for (const cell of cells) {
    if (used + cell.length + 2 > room) {
      groups.push([]);
      used = 0;
    }
    groups[groups.length - 1].push(cell);
    used += cell.length + 2;
  }
  return groups;
}

function fits(page: Page, cells: Uint8Array[]): boolean {
  const used = cells.reduce((sum, c) => sum + c.length + 2, 0);
  return page.start + page.headerSize + used <= PAGE_SIZE;
}

function fill(page: Page, kind: number, cells: Uint8Array[], right: number): Page {
  page.init(kind);
  if (right) page.rightChild = right;
  page.rewrite(cells);
  return page;
}

/* ---------- Checkpoint 7 ---------- */

// en: Deleting takes the cell out of its leaf. A leaf left empty leaves the tree and its page goes
// en: to the free list. Every leaf must stay at the same depth, so an interior page left with no
// en: cells, only a right child, takes a child from a sibling, or joins it.
// pt: Remover tira a célula da folha. Uma folha que fica vazia sai da árvore e a página dela vai
// pt: para a lista de livres. Toda folha precisa ficar na mesma profundidade: uma página interna
// pt: que fica sem células, só com o filho da direita, pega um filho de uma irmã, ou se junta a ela.

function deleteRow(pager: Pager, root: number, rowid: number): boolean {
  const path = findLeaf(pager, root, rowid);
  const leaf = path[path.length - 1];
  if (leaf.index >= leaf.page.cellCount || leafRowid(leaf.page.cell(leaf.index)) !== rowid) return false;
  pager.markDirty(leaf.page);
  leaf.page.removeCell(leaf.index);
  if (leaf.page.cellCount === 0 && path.length > 1) unlink(pager, path, path.length - 1);
  return true;
}

// en: Takes the empty leaf path[level] out of the tree and frees its page.
// pt: Tira a folha vazia path[level] da árvore e libera a página dela.
function unlink(pager: Pager, path: PathStep[], level: number): void {
  const parent = path[level - 1];
  pager.markDirty(parent.page);
  const cells = parent.page.cells();
  if (cells.length === 0) {
    // en: The root had this child only: the table is empty, and the root is a leaf again.
    // pt: A raiz só tinha este filho: a tabela está vazia, e a raiz volta a ser uma folha.
    fill(parent.page, path[level].page.kind, [], 0);
    pager.free(path[level].page.number);
    return;
  }
  if (parent.index < cells.length) {
    cells.splice(parent.index, 1);
  } else {
    // en: It was the right child: the last cell's child takes its place.
    // pt: Era o filho da direita: o filho da última célula toma o lugar dele.
    parent.page.rightChild = interiorChild(cells.pop()!);
  }
  parent.page.rewrite(cells);
  pager.free(path[level].page.number);
  if (parent.page.cellCount === 0) rebalance(pager, path, level - 1);
}

// en: path[level] is an interior page with no cells, only a right child.
// pt: path[level] é uma página interna sem células, só com o filho da direita.
function rebalance(pager: Pager, path: PathStep[], level: number): void {
  const page = path[level].page;
  const only = page.rightChild;
  if (level === 0) {
    // en: A root with a single child takes that child's place, keeping its page number. The tree
    // en: loses a level, and every leaf goes up together.
    // pt: Uma raiz com um filho só toma o lugar dele, mantendo o número da página. A árvore perde
    // pt: um nível, e todas as folhas sobem juntas.
    // en: Page 1 has 100 bytes less: when the cells do not fit there, the root stays with no cells.
    // pt: A página 1 tem 100 bytes a menos: quando as células não cabem nela, a raiz fica sem células.
    const child = pager.page(only);
    if (page.start + (child.isLeaf ? 8 : 12) + child.cells().reduce((sum, c) => sum + c.length + 2, 0) > PAGE_SIZE) return;
    fill(page, child.kind, child.cells(), child.isLeaf ? 0 : child.rightChild);
    pager.free(only);
    return;
  }
  const parent = path[level - 1];
  pager.markDirty(parent.page);
  const parentCells = parent.page.cells();
  const childAt = (i: number) => (i < parentCells.length ? interiorChild(parentCells[i]) : parent.page.rightChild);
  const g = parent.index;

  if (parentCells.length === 0) {
    // en: The parent is a root with this child only: it points straight to what is left.
    // pt: O pai é uma raiz que só tem este filho: ele aponta direto para o que sobrou.
    parent.page.rightChild = only;
    pager.free(page.number);
    rebalance(pager, path, level - 1);
    return;
  }

  if (g > 0) {
    // en: The sibling on the left, whose keys go up to `key`.
    // pt: A irmã da esquerda, cujas chaves vão até `key`.
    const left = pager.page(childAt(g - 1));
    const key = interiorKey(parentCells[g - 1]);
    pager.markDirty(left);
    const leftCells = left.cells();
    if (leftCells.length >= 2) {
      // en: Borrow its last child: it becomes the first child of `page`.
      // pt: Pega o último filho dela emprestado: ele vira o primeiro filho de `page`.
      const last = leftCells.pop()!;
      page.rewrite([interiorCell(left.rightChild, key)]);
      left.rightChild = interiorChild(last);
      left.rewrite(leftCells);
      parentCells[g - 1] = interiorCell(left.number, interiorKey(last));
    } else {
      // en: Join it: the sibling keeps every child, and `page` leaves the tree.
      // pt: Junta com ela: a irmã fica com todos os filhos, e `page` sai da árvore.
      leftCells.push(interiorCell(left.rightChild, key));
      left.rightChild = only;
      left.rewrite(leftCells);
      if (g < parentCells.length) {
        parentCells[g - 1] = interiorCell(left.number, interiorKey(parentCells[g]));
        parentCells.splice(g, 1);
      } else {
        parentCells.pop();
        parent.page.rightChild = left.number;
      }
      pager.free(page.number);
    }
  } else {
    // en: The first child has no sibling on the left: the one on the right, after `key`.
    // pt: O primeiro filho não tem irmã à esquerda: a da direita, depois de `key`.
    const right = pager.page(childAt(1));
    const key = interiorKey(parentCells[0]);
    pager.markDirty(right);
    const rightCells = right.cells();
    if (rightCells.length >= 2) {
      const first = rightCells.shift()!;
      page.rewrite([interiorCell(only, key)]);
      page.rightChild = interiorChild(first);
      right.rewrite(rightCells);
      parentCells[0] = interiorCell(page.number, interiorKey(first));
    } else {
      rightCells.unshift(interiorCell(only, key));
      right.rewrite(rightCells);
      parentCells.shift();
      pager.free(page.number);
    }
  }

  // en: A new key can be a byte longer than the old one: the parent may need to split.
  // pt: Uma chave nova pode ter um byte a mais que a antiga: o pai pode precisar se dividir.
  if (!fits(parent.page, parentCells)) {
    split(pager, path, level - 1, parentCells);
    return;
  }
  parent.page.rewrite(parentCells);
  if (parent.page.cellCount === 0) rebalance(pager, path, level - 1);
}

/* ---------- Checkpoint 8 ---------- */

// en: An index is a b-tree of keys: the indexed values followed by the rowid of the row. Unlike a
// en: table, its interior pages also hold entries, and each entry is in exactly one page.
// pt: Um índice é uma b-tree de chaves: os valores indexados seguidos do rowid da linha. Ao
// pt: contrário da tabela, as páginas internas também guardam entradas, e cada entrada está em
// pt: exatamente uma página.

// en: NULL comes before numbers, and numbers before text. Text compares by code point, the order
// en: of its UTF-8 bytes.
// pt: NULL vem antes dos números, e os números antes do texto. Texto se compara por code point,
// pt: a ordem dos bytes dele em UTF-8.
function compareValues(a: Value, b: Value): number {
  const rank = (v: Value) => (v === null ? 0 : typeof v === 'number' ? 1 : 2);
  if (rank(a) !== rank(b)) return rank(a) - rank(b);
  if (a === null || b === null) return 0;
  if (typeof a === 'number') return a < (b as number) ? -1 : a > (b as number) ? 1 : 0;
  const x = a as string;
  const y = b as string;
  let i = 0;
  let j = 0;
  while (i < x.length && j < y.length) {
    const cx = x.codePointAt(i)!;
    const cy = y.codePointAt(j)!;
    if (cx !== cy) return cx - cy;
    i += cx > 0xffff ? 2 : 1;
    j += cy > 0xffff ? 2 : 1;
  }
  return (x.length - i) - (y.length - j);
}

// en: Compares column by column. When one key ends first, they are equal so far: that is what
// en: lets a search for [value] find every [value, rowid].
// pt: Compara coluna a coluna. Quando uma chave acaba antes, elas são iguais até ali: é isso que
// pt: deixa uma busca por [valor] achar todos os [valor, rowid].
function compareKeys(a: Value[], b: Value[]): number {
  for (let i = 0; i < Math.min(a.length, b.length); i++) {
    const c = compareValues(a[i], b[i]);
    if (c !== 0) return c;
  }
  return 0;
}

function indexLeafCell(record: Uint8Array): Uint8Array {
  const cell = new Uint8Array(varintLength(record.length) + record.length);
  cell.set(record, putVarint(cell, 0, record.length));
  return cell;
}

function indexInteriorCell(child: number, record: Uint8Array): Uint8Array {
  const cell = new Uint8Array(4 + varintLength(record.length) + record.length);
  putU32(cell, 0, child);
  cell.set(record, 4 + putVarint(cell, 4, record.length));
  return cell;
}

// en: The record inside an index cell, leaf or interior.
// pt: O registro dentro de uma célula de índice, de folha ou interna.
function indexRecord(page: Page, cell: Uint8Array): Uint8Array {
  const at = page.isLeaf ? 0 : 4;
  const payload = getVarint(cell, at);
  return cell.subarray(at + payload.size, at + payload.size + payload.value);
}

function indexKey(page: Page, i: number): Value[] {
  return decodeRecord(indexRecord(page, page.cell(i)));
}

class IndexCursor {
  readonly pager: Pager;
  readonly root: number;
  private path: PathStep[] = [];

  constructor(pager: Pager, root: number) {
    this.pager = pager;
    this.root = root;
  }

  // en: On an interior page, index i points at entry i, which comes after child i in order.
  // pt: Numa página interna, o índice i aponta para a entrada i, que vem depois do filho i na ordem.
  get valid(): boolean {
    const top = this.path[this.path.length - 1];
    return top !== undefined && top.index < top.page.cellCount;
  }

  key(): Value[] {
    const top = this.path[this.path.length - 1];
    return indexKey(top.page, top.index);
  }

  private child(page: Page, i: number): number {
    return i < page.cellCount ? getU32(page.cell(i), 0) : page.rightChild;
  }

  // en: Goes down to the first entry >= key, keeping on the path only the levels with entries still ahead.
  // pt: Desce até a primeira entrada >= key, guardando no caminho só os níveis que ainda têm entradas pela frente.
  seek(key: Value[]): boolean {
    this.path = [];
    let n = this.root;
    for (;;) {
      const page = this.pager.page(n);
      let i = 0;
      while (i < page.cellCount && compareKeys(indexKey(page, i), key) < 0) i++;
      this.path.push({ page, index: i });
      if (page.isLeaf) break;
      n = this.child(page, i);
    }
    this.settle();
    return this.valid && compareKeys(this.key(), key) === 0;
  }

  first(): boolean {
    return this.seek([]);
  }

  next(): boolean {
    if (!this.valid) return false;
    const top = this.path[this.path.length - 1];
    top.index++;
    if (!top.page.isLeaf) {
      // en: After an interior entry comes the leftmost entry of the child to its right.
      // pt: Depois de uma entrada interna vem a entrada mais à esquerda do filho à direita dela.
      let n = this.child(top.page, top.index);
      for (;;) {
        const page = this.pager.page(n);
        this.path.push({ page, index: 0 });
        if (page.isLeaf) break;
        n = this.child(page, 0);
      }
    }
    this.settle();
    return this.valid;
  }

  // en: Drops finished levels: the next entry is in the first ancestor that still has one.
  // pt: Descarta os níveis que acabaram: a próxima entrada está no primeiro ancestral que ainda tem uma.
  private settle(): void {
    while (this.path.length > 1 && !this.valid) this.path.pop();
  }
}

function indexInsert(pager: Pager, root: number, key: Value[]): void {
  const record = encodeRecord(key);
  if (indexLeafCell(record).length > 1002) throw new RangeError('indexInsert: key too large for an index page');
  const path: PathStep[] = [];
  let n = root;
  for (;;) {
    const page = pager.page(n);
    let i = 0;
    while (i < page.cellCount && compareKeys(indexKey(page, i), key) < 0) i++;
    path.push({ page, index: i });
    if (page.isLeaf) break;
    n = i < page.cellCount ? getU32(page.cell(i), 0) : page.rightChild;
  }
  const leaf = path[path.length - 1];
  pager.markDirty(leaf.page);
  if (leaf.page.insertCell(leaf.index, indexLeafCell(record))) return;
  const cells = leaf.page.cells();
  cells.splice(leaf.index, 0, indexLeafCell(record));
  splitIndex(pager, path, path.length - 1, cells);
}

// en: The middle entry goes up to the parent; it does not stay in either half.
// pt: A entrada do meio sobe para o pai; ela não fica em nenhuma das metades.
function splitIndex(pager: Pager, path: PathStep[], level: number, cells: Uint8Array[]): void {
  const page = path[level].page;
  const leaf = page.isLeaf;
  const at = splitPoint(cells);
  const left = cells.slice(0, at);
  const middle = cells[at];
  const right = cells.slice(at + 1);
  const middleRecord = indexRecord(page, middle).slice();
  const leftRight = leaf ? 0 : getU32(middle, 0);
  const oldRight = leaf ? 0 : page.rightChild;
  const kind = page.kind;

  if (level === 0) {
    const a = fill(pager.allocate(), kind, left, leftRight);
    const b = fill(pager.allocate(), kind, right, oldRight);
    fill(page, PageKind.INDEX_INTERIOR, [indexInteriorCell(a.number, middleRecord)], b.number);
    trace('split', { page: page.number, into: [a.number, b.number], root: true });
    return;
  }

  const sibling = fill(pager.allocate(), kind, right, oldRight);
  fill(page, kind, left, leftRight);
  trace('split', { page: page.number, into: [page.number, sibling.number] });

  const parent = path[level - 1];
  pager.markDirty(parent.page);
  const parentCells = parent.page.cells();
  if (parent.index < parentCells.length) {
    const old = parentCells[parent.index];
    parentCells[parent.index] = indexInteriorCell(sibling.number, indexRecord(parent.page, old).slice());
  } else {
    parent.page.rightChild = sibling.number;
  }
  parentCells.splice(parent.index, 0, indexInteriorCell(page.number, middleRecord));
  if (fits(parent.page, parentCells)) {
    parent.page.rewrite(parentCells);
  } else {
    splitIndex(pager, path, level - 1, parentCells);
  }
}
