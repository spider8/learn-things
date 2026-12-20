// The log of part 4 is SQLite's WAL, byte for byte. Ready: putU32, getU32, PAGE_SIZE,
// WAL_HEADER (32), FRAME_HEADER (24), FRAME_SIZE (4120), WAL_MAGIC_BE, WAL_VERSION and the
// classes Wal and WalFile.

// The checksum of `length` bytes from `at`, as 32-bit words two at a time, continuing `previous`.
function walChecksum(bytes: Uint8Array, at: number, length: number, previous: [number, number], bigEndian: boolean): [number, number] {
  return previous; // TODO
}

// Appends one transaction to the log: one frame per page, the last one the commit, then one sync.
function walAppend(wal: Wal, pages: { page: number; data: Uint8Array }[], dbSize: number): void {
  // TODO
}
