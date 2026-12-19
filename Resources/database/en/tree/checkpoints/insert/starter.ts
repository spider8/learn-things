// Inserting a row into a table b-tree. From the earlier checkpoints you have encodeRecord,
// putVarint, varintLength, putU32, PageKind, Page (insertCell, cells, rewrite, init) and the
// pager (page, markDirty, allocate). From the cursor checkpoint, findLeaf(pager, root, rowid)
// returns the path [{ page, index }] from the root to the leaf where rowid is or would be.

// Inserts the row with this rowid. Throws if the rowid is taken or the row does not fit in a page.
function insertRow(pager: Pager, root: number, rowid: number, values: Value[]): void {
  // TODO
}
