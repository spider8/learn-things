// O log da parte 4 é o WAL do SQLite, byte a byte. Prontos: putU32, getU32, PAGE_SIZE,
// WAL_HEADER (32), FRAME_HEADER (24), FRAME_SIZE (4120), WAL_MAGIC_BE, WAL_VERSION e as
// classes Wal e WalFile.

// A soma de `length` bytes a partir de `at`, como palavras de 32 bits duas a duas, continuando `previous`.
function walChecksum(bytes: Uint8Array, at: number, length: number, previous: [number, number], bigEndian: boolean): [number, number] {
  return previous; // TODO
}

// Acrescenta uma transação ao log: um quadro por página, o último é o commit, depois um sync.
function walAppend(wal: Wal, pages: { page: number; data: Uint8Array }[], dbSize: number): void {
  // TODO
}
