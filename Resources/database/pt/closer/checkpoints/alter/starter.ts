// O ALTER TABLE edita o texto do CREATE TABLE guardado na sqlite_schema: uma linha
// tem valores por posição e nenhum nome, então só o DROP COLUMN regrava linhas.
// Prontos: Catalog, tokenize, parse, Cursor, insertRow, deleteRow, SQLError,
// getU32, putU32 e Header.

// RENAME TO: a linha da tabela, o CREATE TABLE dela e cada CREATE INDEX da tabela
// ganham o nome novo.
function renameTable(pager: Pager, table: string, to: string): void {
  // TODO
}

// RENAME COLUMN: o token do nome no CREATE TABLE e no CREATE INDEX sobre essa
// coluna.
function renameColumn(pager: Pager, table: string, column: string, to: string): void {
  // TODO
}

// ADD COLUMN: a definição, como foi escrita, entra antes do ")" que fecha as
// colunas. Nenhuma linha muda.
function addColumn(pager: Pager, table: string, definition: string): void {
  // TODO
}

// DROP COLUMN: a definição sai do texto, e toda linha que tem o valor o perde.
// Devolve quantas linhas foram regravadas.
function dropColumn(pager: Pager, table: string, column: string): number {
  return 0; // TODO
}
