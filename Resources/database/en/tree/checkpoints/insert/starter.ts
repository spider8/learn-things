// Inserting a row into a table b-tree. Ready for you: encodeRecord, putVarint, varintLength,
// putU32, PageKind, Page (insertCell, cells, rewrite, init), the pager (page, markDirty,
// allocate) and findLeaf(pager, root, rowid), which returns the path [{ page, index }] from the
// root to the leaf where rowid is or would be. The statement says what each one does.

// Inserts the row with this rowid. Throws if the rowid is taken or the row does not fit in a page.
function insertRow(pager: Pager, root: number, rowid: number, values: Value[]): void {
  // TODO
}
