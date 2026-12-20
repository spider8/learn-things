// After a crash, the log on the disk is all there is. Ready: walChecksum and walAppend (from the
// last checkpoint), getU32, the WAL constants and the classes Wal and WalFile.

// A Wal over `file` with every frame of every whole commit, and nothing after the last one.
function walOpen(file: WalFile): Wal {
  const wal = new Wal(file);
  // TODO
  return wal;
}

// The newest frame of `page` among the first `limit` frames, or 0.
function walFind(wal: Wal, page: number, limit: number): number {
  return 0; // TODO
}
