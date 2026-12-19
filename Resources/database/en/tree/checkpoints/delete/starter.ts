// Deleting a row from a table b-tree. From the earlier checkpoints you have the pager
// (page, markDirty, free), Page (removeCell, cells, rewrite, rightChild), findLeaf,
// leafRowid, interiorChild, interiorKey, interiorCell and fill(page, kind, cells, rightChild).

// Deletes the row with this rowid. True if it was there, false if not.
function deleteRow(pager: Pager, root: number, rowid: number): boolean {
  return false; // TODO
}
