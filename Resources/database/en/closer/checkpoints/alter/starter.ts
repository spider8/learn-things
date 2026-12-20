// ALTER TABLE edits the CREATE TABLE text kept in sqlite_schema: a row has values
// by position and no names, so only DROP COLUMN rewrites rows. Ready: Catalog,
// tokenize, parse, Cursor, insertRow, deleteRow, SQLError, getU32, putU32, Header.

// RENAME TO: the table row, its CREATE TABLE and every CREATE INDEX of the table
// get the new name.
function renameTable(pager: Pager, table: string, to: string): void {
  // TODO
}

// RENAME COLUMN: the name token in the CREATE TABLE and in the CREATE INDEX on
// that column.
function renameColumn(pager: Pager, table: string, column: string, to: string): void {
  // TODO
}

// ADD COLUMN: the definition, as written, goes before the ")" that closes the
// columns. No row changes.
function addColumn(pager: Pager, table: string, definition: string): void {
  // TODO
}

// DROP COLUMN: the definition leaves the text, and every row that has the value
// loses it. Returns how many rows were rewritten.
function dropColumn(pager: Pager, table: string, column: string): number {
  return 0; // TODO
}
