// Remover uma linha da b-tree de uma tabela. Dos checkpoints anteriores você tem o pager
// (page, markDirty, free), Page (removeCell, cells, rewrite, rightChild), findLeaf, leafRowid,
// interiorChild, interiorKey, interiorCell e fill(page, kind, cells, rightChild).

// Remove a linha com este rowid. Verdadeiro se ela estava lá, falso se não.
function deleteRow(pager: Pager, root: number, rowid: number): boolean {
  return false; // TODO
}
