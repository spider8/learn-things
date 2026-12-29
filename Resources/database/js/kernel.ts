/* O que vem pronto no banco de bolso: o disco, o texto em UTF-8 e os números do cabeçalho do
   arquivo. As peças do aluno (reference.ts) e a camada de comandos (commands.ts) rodam em cima
   disto. O que o Swift lê do objeto global é declarado com var. */

var PAGE_SIZE = 4096;

/* Um valor de uma coluna: NULL, número (inteiro ou real) ou texto. */
type Value = null | number | string;

/* ---------- UTF-8 ----------
   O JavaScriptCore não tem TextEncoder. */

function utf8Encode(text: string): Uint8Array {
  const out: number[] = [];
  for (const ch of text) {
    const c = ch.codePointAt(0)!;
    if (c < 0x80) out.push(c);
    else if (c < 0x800) out.push(0xc0 | (c >> 6), 0x80 | (c & 63));
    else if (c < 0x10000) out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63));
    else out.push(0xf0 | (c >> 18), 0x80 | ((c >> 12) & 63), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63));
  }
  return Uint8Array.from(out);
}

function utf8Decode(bytes: Uint8Array): string {
  let text = '';
  for (let i = 0; i < bytes.length; ) {
    const b = bytes[i];
    let c: number;
    let n: number;
    if (b < 0x80) { c = b; n = 1; }
    else if (b < 0xe0) { c = b & 31; n = 2; }
    else if (b < 0xf0) { c = b & 15; n = 3; }
    else { c = b & 7; n = 4; }
    for (let k = 1; k < n; k++) c = (c << 6) | (bytes[i + k] & 63);
    text += String.fromCodePoint(c);
    i += n;
  }
  return text;
}

/* ---------- Números em big-endian ---------- */

function getU16(b: Uint8Array, at: number): number {
  return (b[at] << 8) | b[at + 1];
}

function putU16(b: Uint8Array, at: number, v: number): void {
  b[at] = (v >> 8) & 255;
  b[at + 1] = v & 255;
}

function getU32(b: Uint8Array, at: number): number {
  return ((b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3]) >>> 0;
}

function putU32(b: Uint8Array, at: number, v: number): void {
  b[at] = (v >>> 24) & 255;
  b[at + 1] = (v >>> 16) & 255;
  b[at + 2] = (v >>> 8) & 255;
  b[at + 3] = v & 255;
}

/* ---------- O registro do que aconteceu ----------
   O disco, o pager e a árvore contam aqui o que fizeram. O Banco de bolso desenha a partir disto;
   nos testes ninguém escuta. */

interface TraceEvent {
  kind: string;
  page?: number;
  [field: string]: unknown;
}

/* A lista tem teto; as contas do comando (passos, divisões, páginas tocadas) não têm. */
var __trace = { events: [] as TraceEvent[], on: false, total: 0, splits: 0, pages: new Set<number>() };

function startTrace(): void {
  __trace.events = [];
  __trace.total = 0;
  __trace.splits = 0;
  __trace.pages = new Set();
  __trace.on = true;
}

function trace(kind: string, fields: Record<string, unknown> = {}): void {
  if (!__trace.on) return;
  __trace.total++;
  if (kind === 'split') __trace.splits++;
  for (const n of [fields.page, fields.into].flat()) {
    if (Number.isInteger(n)) __trace.pages.add(n as number);
  }
  if (__trace.events.length < 600) __trace.events.push({ kind, ...fields });
}

/* ---------- O disco ----------
   Um arquivo de páginas de 4 KB, numeradas a partir de 1, guardado em memória. Ler e gravar
   copiam a página inteira, como um disco de verdade, e cada operação é contada. */

/* O que a Queda de energia precisa saber de cada arquivo: as gravações e os sync, em ordem, com
   os bytes de cada gravação. Fica desligado fora dela. */
interface FileOp {
  file: 'db' | 'wal';
  kind: 'write' | 'sync' | 'truncate';
  /* Numa gravação do banco, a página; numa do WAL, onde ela começa no arquivo. */
  page?: number;
  offset?: number;
  data?: Uint8Array;
  size?: number;
}

var __ops: { list: FileOp[]; on: boolean } = { list: [], on: false };

function recordOp(op: FileOp): void {
  if (__ops.on) __ops.list.push(op);
}

class Disk {
  private pages: Uint8Array[] = [];
  reads = 0;
  writes = 0;
  syncs = 0;

  static fromBytes(bytes: Uint8Array): Disk {
    const disk = new Disk();
    for (let at = 0; at + PAGE_SIZE <= bytes.length; at += PAGE_SIZE) {
      disk.pages.push(bytes.slice(at, at + PAGE_SIZE));
    }
    return disk;
  }

  pageCount(): number {
    return this.pages.length;
  }

  read(n: number): Uint8Array {
    if (n < 1 || n > this.pages.length) {
      throw new RangeError(`Disk.read(${n}): the file has ${this.pages.length} pages`);
    }
    this.reads++;
    trace('read', { page: n });
    return this.pages[n - 1].slice();
  }

  write(n: number, data: Uint8Array): void {
    if (n < 1 || n > this.pages.length + 1) {
      throw new RangeError(`Disk.write(${n}): the file has ${this.pages.length} pages; it grows one page at a time`);
    }
    if (data.length !== PAGE_SIZE) throw new RangeError(`Disk.write(${n}): a page has ${PAGE_SIZE} bytes, not ${data.length}`);
    this.writes++;
    trace('write', { page: n });
    this.pages[n - 1] = data.slice();
    recordOp({ file: 'db', kind: 'write', page: n, data: this.pages[n - 1] });
  }

  /* Espera as gravações chegarem ao disco de verdade. Aqui é só uma marca: a Queda de energia
     decide o que se perde entre um sync e outro. */
  sync(): void {
    this.syncs++;
    trace('sync', { file: 'db' });
    recordOp({ file: 'db', kind: 'sync' });
  }

  /* A página como está no disco, sem contar como leitura: é como a tela do laboratório olha. */
  peek(n: number): Uint8Array {
    return this.pages[n - 1];
  }

  /* O arquivo inteiro, para gravar no Mac ou abrir com o SQLite. */
  bytes(): Uint8Array {
    const out = new Uint8Array(this.pages.length * PAGE_SIZE);
    this.pages.forEach((p, i) => out.set(p, i * PAGE_SIZE));
    return out;
  }
}

/* ---------- O cabeçalho do arquivo ----------
   Os primeiros 100 bytes da página 1. Os campos que o banco de bolso usa. */

var Header = {
  CHANGE_COUNTER: 24,
  PAGE_COUNT: 28,
  FIRST_FREELIST_TRUNK: 32,
  FREELIST_COUNT: 36,
  SCHEMA_COOKIE: 40,
  VERSION_VALID_FOR: 92,
  SIZE: 100,
};

/* Uma página 1 nova: o cabeçalho do arquivo e, depois dele, a folha vazia da sqlite_schema. */
function newFirstPage(): Uint8Array {
  const b = new Uint8Array(PAGE_SIZE);
  b.set(utf8Encode('SQLite format 3\0'), 0);
  putU16(b, 16, PAGE_SIZE);
  b[18] = 1; // gravação sem WAL
  b[19] = 1; // leitura sem WAL
  b[20] = 0; // bytes reservados no fim de cada página
  b[21] = 64; // fração máxima de payload embutido (fixo no formato)
  b[22] = 32; // fração mínima
  b[23] = 32; // fração da folha
  putU32(b, Header.PAGE_COUNT, 1);
  putU32(b, 44, 4); // formato do esquema: 4 aceita os tipos 8 e 9 (0 e 1 sem bytes)
  putU32(b, 56, 1); // texto em UTF-8
  putU32(b, 96, 3054000); // a versão do SQLite que o formato imita
  b[100] = 13; // a sqlite_schema começa como uma folha de tabela vazia
  putU16(b, 105, PAGE_SIZE);
  return b;
}

/* ---------- O arquivo do WAL ----------
   O -wal do SQLite: um cabeçalho de 32 bytes e quadros de 24 + 4096 bytes, um depois do outro.
   É um arquivo de bytes, e não de páginas: cresce do tamanho que cada gravação pedir. */

var WAL_HEADER = 32;
var FRAME_HEADER = 24;
var FRAME_SIZE = FRAME_HEADER + PAGE_SIZE;
/* O magic diz a ordem das palavras nas somas: ...83 é big-endian, ...82 little-endian. */
var WAL_MAGIC_BE = 0x377f0683;
var WAL_MAGIC_LE = 0x377f0682;
var WAL_VERSION = 3007000;

class WalFile {
  private data = new Uint8Array(0);
  private length = 0;
  reads = 0;
  writes = 0;
  syncs = 0;

  static fromBytes(bytes: Uint8Array): WalFile {
    const file = new WalFile();
    file.data = bytes.slice();
    file.length = bytes.length;
    return file;
  }

  get size(): number {
    return this.length;
  }

  read(offset: number, length: number): Uint8Array {
    const out = new Uint8Array(length);
    if (offset < this.length) out.set(this.data.subarray(offset, Math.min(offset + length, this.length)));
    return out;
  }

  write(offset: number, bytes: Uint8Array): void {
    if (offset > this.length) throw new RangeError(`WalFile.write(${offset}): the file has ${this.length} bytes`);
    const end = offset + bytes.length;
    if (end > this.data.length) {
      const grown = new Uint8Array(Math.max(end, this.data.length * 2, 4 * FRAME_SIZE));
      grown.set(this.data.subarray(0, this.length));
      this.data = grown;
    }
    this.data.set(bytes, offset);
    this.length = Math.max(this.length, end);
    this.writes++;
    // Um quadro começa pelo número da página que guarda.
    const frame = offset >= WAL_HEADER && (offset - WAL_HEADER) % FRAME_SIZE === 0 && bytes.length >= 4;
    trace('wal-write', { offset, size: bytes.length, ...(frame ? { page: getU32(bytes, 0) } : {}) });
    recordOp({ file: 'wal', kind: 'write', offset, data: bytes.slice() });
  }

  sync(): void {
    this.syncs++;
    trace('sync', { file: 'wal' });
    recordOp({ file: 'wal', kind: 'sync' });
  }

  truncate(size: number): void {
    this.length = Math.min(size, this.length);
    recordOp({ file: 'wal', kind: 'truncate', size });
  }

  bytes(): Uint8Array {
    return this.data.slice(0, this.length);
  }
}

/* O sal de um WAL novo vem daqui, e não do relógio: o mesmo comando dá sempre o mesmo arquivo. */
var __salt = { seed: 0x5eed1e55 };

function nextSalt(): number {
  __salt.seed = (Math.imul(__salt.seed, 1103515245) + 12345) >>> 0;
  return __salt.seed;
}

/* Lançado quando outra conexão já escreve, ou quando o snapshot de quem quer escrever ficou velho.
   A mensagem é a do SQLITE_BUSY. */
class BusyError extends Error {
  constructor(message = 'database is locked') {
    super(message);
    this.name = 'BusyError';
  }
}

/* Um leitor: o último quadro que ele enxerga do WAL. 0 quer dizer só o arquivo do banco. */
interface Snapshot {
  mark: number;
}

/* O estado do WAL que as peças da parte 4 leem e mudam. No SQLite boa parte disto mora no -shm,
   o índice do WAL compartilhado entre processos; aqui fica na memória. */
class Wal {
  readonly file: WalFile;
  /* Do cabeçalho: o número do checkpoint e os dois sais, que todo quadro válido repete. */
  checkpointSeq = 0;
  salt1 = 0;
  salt2 = 0;
  /* Se as somas são em big-endian, como as que este banco grava. */
  bigEndian = true;
  /* O último quadro do último commit inteiro: o mxFrame do SQLite. */
  frames = 0;
  /* A soma de verificação depois do quadro `frames` (ou do cabeçalho, sem quadros). */
  checksum: [number, number] = [0, 0];
  /* Para cada página, os quadros que a guardam, em ordem crescente. Só quadros de commits inteiros. */
  index = new Map<number, number[]>();
  /* Quantas páginas o banco tem depois do último commit. */
  dbSize = 0;
  /* Até que quadro o conteúdo já foi copiado de volta para o arquivo do banco. */
  backfilled = 0;
  /* Os leitores abertos e o escritor, se houver. */
  readers: Snapshot[] = [];
  writer: Snapshot | null = null;

  constructor(file: WalFile = new WalFile()) {
    this.file = file;
    this.salt1 = nextSalt();
    this.salt2 = nextSalt();
  }

  /* Onde começa o quadro k (contando de 1) no arquivo. */
  static offset(k: number): number {
    return WAL_HEADER + (k - 1) * FRAME_SIZE;
  }

  /* Os 4096 bytes da página guardada no quadro k. Conta como uma leitura. */
  frameData(k: number): Uint8Array {
    this.file.reads++;
    trace('wal-read', { frame: k, page: getU32(this.file.read(Wal.offset(k), 4), 0) });
    return this.file.read(Wal.offset(k) + FRAME_HEADER, PAGE_SIZE);
  }

  /* O tamanho do banco gravado no quadro de commit k. */
  commitSize(k: number): number {
    return getU32(this.file.read(Wal.offset(k) + 4, 4), 0);
  }
}

/* ---------- Estatísticas ----------
   O que um ANALYZE deixaria à mão do planner. Só o desafio do intervalo as preenche: sem elas as
   duas funções devolvem null, e o planner segue as regras do checkpoint 12. */
interface TableStats {
  /* Quantas páginas a tabela tem. */
  pages: number;
  /* O nome do índice com histograma, quantas entradas ele tem, e os limites de grupos com a mesma
     quantidade de linhas, do menor valor ao maior. */
  index: string;
  rows: number;
  bounds: number[];
}

var __stats: Record<string, TableStats> = {};

/* Quantas páginas uma varredura desta tabela lê, ou null sem estatísticas. */
function tablePages(table: { name: string }): number | null {
  return __stats[table.name]?.pages ?? null;
}

/* Quantas linhas do índice devem cair entre os dois limites (null: sem limite), ou null sem
   estatísticas. Dentro de um grupo do histograma, supõe os valores espalhados por igual. */
function estimateRows(index: { name: string }, low: { value: Value } | null, high: { value: Value } | null): number | null {
  const stats = Object.values(__stats).find(s => s.index === index.name);
  if (!stats) return null;
  const groups = stats.bounds.length - 1;
  const before = (value: Value): number => {
    if (typeof value !== 'number') return value === null ? 0 : 1;
    for (let i = 0; i < groups; i++) {
      const [from, to] = [stats.bounds[i], stats.bounds[i + 1]];
      if (value <= from) return i / groups;
      if (value < to) return (i + (value - from) / (to - from)) / groups;
    }
    return 1;
  };
  const share = (high ? before(high.value) : 1) - (low ? before(low.value) : 0);
  return Math.round(stats.rows * Math.max(share, 0));
}
