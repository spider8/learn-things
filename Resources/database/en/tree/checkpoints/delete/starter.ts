// Deleting a row from a table b-tree. Ready for you: the pager (page, markDirty, free), Page
// (removeCell, cells, rewrite, rightChild), findLeaf, leafRowid, interiorChild, interiorKey,
// interiorCell, fill(page, kind, cells, rightChild), and fits and split for when a parent has
// to split. The statement says what each one does.

// Deletes the row with this rowid. True if it was there, false if not.
function deleteRow(pager: Pager, root: number, rowid: number): boolean {
  return false; // TODO
}
