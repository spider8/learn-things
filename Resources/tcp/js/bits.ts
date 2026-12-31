/* The warm-up pieces: what a byte is and how a header packs fields into it. Runs after http.ts.
   Like stack.ts, a checkpoint's comments are shown as its solution, so they come in `// en:` and
   `// pt:` pairs. A byte is a number from 0 to 255, and a packet is a list of them. */

/* The pieces of this file, of wire.ts and of driver.ts call each other by name. For the full path
   to run every piece the student wrote, and not just the outermost one, the engine rebinds the
   names before the run. Tests never call this: there, each piece runs against the reference ones. */
function __useBits(mine: Record<string, any>): void {
  if (mine.toHex) toHex = mine.toHex;
  if (mine.toBits) toBits = mine.toBits;
  if (mine.fromHex) fromHex = mine.fromHex;
  if (mine.hasFlag) hasFlag = mine.hasFlag;
  if (mine.setFlag) setFlag = mine.setFlag;
  if (mine.clearFlag) clearFlag = mine.clearFlag;
  if (mine.toggleFlag) toggleFlag = mine.toggleFlag;
  if (mine.highNibble) highNibble = mine.highNibble;
  if (mine.lowNibble) lowNibble = mine.lowNibble;
  if (mine.joinNibbles) joinNibbles = mine.joinNibbles;
  if (mine.readBits) readBits = mine.readBits;
  if (mine.writeU16) writeU16 = mine.writeU16;
  if (mine.readU16) readU16 = mine.readU16;
  if (mine.writeU32) writeU32 = mine.writeU32;
  if (mine.readU32) readU32 = mine.readU32;
  if (mine.readU16LE) readU16LE = mine.readU16LE;
}

/* ---------- Checkpoint 1 ---------- */

function toHex(bytes: number[]): string {
  return bytes.map(byte => byte.toString(16).padStart(2, '0')).join(' ');
}

function toBits(byte: number): string {
  return byte.toString(2).padStart(8, '0');
}

function fromHex(text: string): number[] {
  const digits = text.replace(/\s/g, '');
  // en: parseInt stops at the first bad letter without a word, so check before converting.
  // pt: O parseInt para na primeira letra errada sem avisar, então confira antes de converter.
  if (!/^[0-9a-f]*$/i.test(digits)) throw new Error('not hexadecimal: ' + JSON.stringify(text));
  if (digits.length % 2 !== 0) throw new Error('half a byte: ' + JSON.stringify(text));
  const bytes: number[] = [];
  for (let i = 0; i < digits.length; i += 2) bytes.push(parseInt(digits.slice(i, i + 2), 16));
  return bytes;
}

/* ---------- Checkpoint 2 ---------- */

function hasFlag(byte: number, mask: number): boolean {
  // en: With a mask of several bits, all of them must be on.
  // pt: Com uma máscara de vários bits, todos precisam estar ligados.
  return (byte & mask) === mask;
}

function setFlag(byte: number, mask: number): number {
  return byte | mask;
}

function clearFlag(byte: number, mask: number): number {
  return byte & ~mask;
}

function toggleFlag(byte: number, mask: number): number {
  return byte ^ mask;
}

/* ---------- Checkpoint 3 ---------- */

function highNibble(byte: number): number {
  return byte >>> 4;
}

function lowNibble(byte: number): number {
  return byte & 0x0f;
}

function joinNibbles(high: number, low: number): number {
  return (high << 4) | low;
}

function readBits(bytes: number[], start: number, count: number): number {
  let value = 0;
  for (let i = start; i < start + count; i++) {
    // en: Bit 0 is the leftmost one of the first byte, as in the RFC drawings.
    // pt: O bit 0 é o mais à esquerda do primeiro byte, como nos desenhos das RFCs.
    const bit = (bytes[i >>> 3] >>> (7 - (i % 8))) & 1;
    // en: Times 2 and not << 1: with 32 bits, << would give a negative number.
    // pt: Vezes 2, e não << 1: com 32 bits, o << daria um número negativo.
    value = value * 2 + bit;
  }
  return value;
}

/* ---------- Checkpoint 4 ---------- */

function writeU16(n: number): number[] {
  return [(n >>> 8) & 0xff, n & 0xff];
}

function readU16(bytes: number[], at: number): number {
  return bytes[at] * 256 + bytes[at + 1];
}

function writeU32(n: number): number[] {
  return [(n >>> 24) & 0xff, (n >>> 16) & 0xff, (n >>> 8) & 0xff, n & 0xff];
}

function readU32(bytes: number[], at: number): number {
  // en: Multiplying keeps the number positive; bytes[at] << 24 would not.
  // pt: A multiplicação mantém o número positivo; bytes[at] << 24 não manteria.
  return readU16(bytes, at) * 65536 + readU16(bytes, at + 2);
}

function readU16LE(bytes: number[], at: number): number {
  return bytes[at] + bytes[at + 1] * 256;
}
