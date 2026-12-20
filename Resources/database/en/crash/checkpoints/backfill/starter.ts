// The checkpoint moves pages from the log back into the database file. Ready: walFind (from the
// last checkpoint), nextSalt and the classes Wal and Disk.

// Copies into `disk` the newest version of each page among the first `limit` frames, and starts
// the log over when everything is copied and nobody reads it. Returns how many pages it copied.
function walCheckpoint(wal: Wal, disk: Disk, limit: number): number {
  return 0; // TODO
}
