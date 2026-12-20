// Many readers and one writer share the log. Ready: the interface Snapshot { mark }, BusyError,
// and the fields wal.readers and wal.writer.

// A new reader: it will see the log up to the last commit there is now.
function beginRead(wal: Wal): Snapshot {
  return { mark: 0 }; // TODO
}

// This reader is done.
function endRead(wal: Wal, snapshot: Snapshot): void {
  // TODO
}

// The reader `snapshot` wants to write: it becomes the writer, or BusyError.
function beginWrite(wal: Wal, snapshot: Snapshot): void {
  // TODO
}

// The writer `snapshot` is done writing.
function endWrite(wal: Wal, snapshot: Snapshot): void {
  // TODO
}

// The last frame a checkpoint may copy without taking a page from under a reader.
function checkpointLimit(wal: Wal): number {
  return 0; // TODO
}
