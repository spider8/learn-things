// Fields that do not fill a byte, or that cross from one byte to the next.

// The first half of the byte, from 0 to 15.
function highNibble(byte: number): number {
  return -1; // TODO
}

// The second half.
function lowNibble(byte: number): number {
  return -1; // TODO
}

// The two halves back in one byte.
function joinNibbles(high: number, low: number): number {
  return -1; // TODO
}

// count bits starting at bit start. Bit 0 is the most significant of bytes[0].
function readBits(bytes: number[], start: number, count: number): number {
  return -1; // TODO
}
