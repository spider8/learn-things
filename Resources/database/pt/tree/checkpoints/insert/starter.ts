// Inserir uma linha na b-tree de uma tabela. Dos checkpoints anteriores você tem encodeRecord,
// putVarint, varintLength, putU32, PageKind, Page (insertCell, cells, rewrite, init) e o pager
// (page, markDirty, allocate). Do checkpoint do cursor, findLeaf(pager, root, rowid) devolve o
// caminho [{ page, index }] da raiz até a folha onde o rowid está ou estaria.

// Insere a linha com este rowid. Lança erro se o rowid já existe ou se a linha não cabe numa página.
function insertRow(pager: Pager, root: number, rowid: number, values: Value[]): void {
  // TODO
}
