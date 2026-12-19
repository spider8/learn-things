// Records: a row of values in bytes, the way SQLite writes it inside a page.
// varintLength, putVarint and getVarint are ready from the previous checkpoint, and so are
// utf8Encode and utf8Decode. A DataView reads and writes float64 in big-endian.

// The bytes of a record: the header (its own size, then one serial type per value), then the values.
function encodeRecord(values: Value[]): Uint8Array {
  return new Uint8Array(0); // TODO
}

// The values of a record, in column order.
function decodeRecord(bytes: Uint8Array): Value[] {
  return []; // TODO
}
