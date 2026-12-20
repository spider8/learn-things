// Inserir uma linha na b-tree de uma tabela. Vêm prontos: encodeRecord, putVarint, varintLength,
// putU32, PageKind, Page (insertCell, cells, rewrite, init), o pager (page, markDirty, allocate)
// e findLeaf(pager, root, rowid), que devolve o caminho [{ page, index }] da raiz até a folha
// onde o rowid está ou estaria. O enunciado diz o que cada um faz.

// Insere a linha com este rowid. Lança erro se o rowid já existe ou se a linha não cabe numa página.
function insertRow(pager: Pager, root: number, rowid: number, values: Value[]): void {
  // TODO
}
