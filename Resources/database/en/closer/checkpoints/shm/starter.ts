// The -shm, the index that lets processes share one log. Ready: ShmFile, the Shm and ShmLocks
// interfaces, WalIndexHeader, the SHM_ and ShmInfo constants, WAL_READ_LOCK(i), shmBlockOf,
// shmZero, getU16LE, putU16LE, getU32LE, putU32LE, and walChecksum from checkpoint 13.

// Frame `frame` holds `page`: write the page in its block's list and a hash slot that points back.
function shmAppend(shm: Shm, frame: number, page: number): void {
  // TODO
}

// The newest frame from min to max that holds the page, or 0.
function shmFind(shm: Shm, page: number, min: number, max: number): number {
  return 0; // TODO
}

// The header twice at the start of block 0: copy 2 first, then copy 1.
function shmWriteHeader(shm: Shm, header: WalIndexHeader): void {
  // TODO
}

// The header, or null when the copies differ, it was never written, or the checksum is wrong.
function shmReadHeader(shm: Shm): WalIndexHeader | null {
  return null; // TODO
}

// A reader that sees the log up to `frames` holds a read mark: its number, or -1 to try again.
function shmBeginRead(shm: Shm, frames: number): number {
  return -1; // TODO
}
