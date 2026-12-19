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

var __trace: { events: TraceEvent[]; on: boolean } = { events: [], on: false };

function trace(kind: string, fields: Record<string, unknown> = {}): void {
  if (__trace.on && __trace.events.length < 20000) __trace.events.push({ kind, ...fields });
}

/* ---------- O disco ----------
   Um arquivo de páginas de 4 KB, numeradas a partir de 1, guardado em memória. Ler e gravar
   copiam a página inteira, como um disco de verdade, e cada operação é contada. */

class Disk {
  private pages: Uint8Array[] = [];
  reads = 0;
  writes = 0;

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
