// The catalog keeps the schema inside the file: one row of sqlite_schema (the table whose root
// is page 1) per table or index, [type, name, tbl_name, rootpage, sql]. Ready: Cursor,
// insertRow, indexInsert, tableRow, parse, SQLError, getU32, putU32, Header and PageKind.

class Catalog {
  readonly pager: Pager;

  constructor(pager: Pager) {
    this.pager = pager;
  }

  // Every table, in the order of sqlite_schema, with its columns read from the stored SQL.
  tables(): TableInfo[] {
    return []; // TODO
  }

  // Every index, in the order of sqlite_schema.
  indexes(): IndexInfo[] {
    return []; // TODO
  }

  // The table with this name, ignoring case. Throws SQLError('no such table: …') when there is none.
  table(name: string): TableInfo {
    return { name, root: 0, columns: [], strict: false }; // TODO
  }

  // A new table: an empty leaf for its root, a row in sqlite_schema, the schema cookie + 1.
  // STRICT goes at the end of its SQL only when strict is true.
  createTable(name: string, columns: Column[], strict: boolean): TableInfo {
    return { name, root: 0, columns, strict }; // TODO
  }

  // A new index on one column, with every row the table already has.
  createIndex(name: string, table: string, column: string): IndexInfo {
    return { name, table, column, root: 0 }; // TODO
  }
}
