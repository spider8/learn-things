// Varints: integers from 0 to 2^53 - 1 in 1 to 8 bytes, the way SQLite writes them.

// How many bytes value takes as a varint.
function varintLength(value: number): number {
  return 1; // TODO
}

// Writes value into buffer starting at `at` and returns how many bytes it used.
function putVarint(buffer: Uint8Array, at: number, value: number): number {
  return 0; // TODO
}

// Reads the varint that starts at `at`: its value and how many bytes it takes.
function getVarint(buffer: Uint8Array, at: number): { value: number; size: number } {
  return { value: 0, size: 1 }; // TODO
}
