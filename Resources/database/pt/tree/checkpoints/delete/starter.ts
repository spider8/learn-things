// Remover uma linha da b-tree de uma tabela. Vêm prontos: o pager (page, markDirty, free), Page
// (removeCell, cells, rewrite, rightChild), findLeaf, leafRowid, interiorChild, interiorKey,
// interiorCell, fill(page, kind, cells, rightChild), e fits e split para quando um pai precisa
// se dividir. O enunciado diz o que cada um faz.

// Remove a linha com este rowid. Verdadeiro se ela estava lá, falso se não.
function deleteRow(pager: Pager, root: number, rowid: number): boolean {
  return false; // TODO
}
