// O catálogo guarda o esquema dentro do arquivo: uma linha da sqlite_schema (a tabela cuja raiz
// é a página 1) por tabela ou índice, [type, name, tbl_name, rootpage, sql]. Prontos: Cursor,
// insertRow, indexInsert, tableRow, parse, SQLError, getU32, putU32, Header e PageKind.

class Catalog {
  readonly pager: Pager;

  constructor(pager: Pager) {
    this.pager = pager;
  }

  // Todas as tabelas, na ordem da sqlite_schema, com as colunas lidas do SQL guardado.
  tables(): TableInfo[] {
    return []; // TODO
  }

  // Todos os índices, na ordem da sqlite_schema.
  indexes(): IndexInfo[] {
    return []; // TODO
  }

  // A tabela com esse nome, sem diferenciar maiúsculas. Lança SQLError('no such table: …') quando não há.
  table(name: string): TableInfo {
    return { name, root: 0, columns: [], strict: false }; // TODO
  }

  // Uma tabela nova: uma folha vazia para a raiz, uma linha na sqlite_schema, a versão do esquema + 1.
  // O STRICT vai no fim do SQL dela só quando strict é true.
  createTable(name: string, columns: Column[], strict: boolean): TableInfo {
    return { name, root: 0, columns, strict }; // TODO
  }

  // Um índice novo numa coluna, com toda linha que a tabela já tem.
  createIndex(name: string, table: string, column: string): IndexInfo {
    return { name, table, column, root: 0 }; // TODO
  }
}
