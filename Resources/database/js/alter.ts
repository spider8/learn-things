/* A peça de referência do ALTER TABLE, da parte 5. O trecho depois do marcador "Checkpoint 18" é a
   solução do checkpoint, como em pieces.ts. Roda depois de query.ts: usa o Catalog, o tokenize e o
   parse do sql.ts, e as peças da árvore para regravar linhas. */

/* ---------- Checkpoint 18 ---------- */

// en: The columns of a table exist in one place only: the CREATE TABLE text in sqlite_schema. A row
// en: is a list of values by position, with no names in it. So renaming a table or a column, or
// en: adding one at the end, is editing that text, and no row changes. Only DROP COLUMN has to
// en: rewrite the rows, because every value after the dropped one moves one position back.
// pt: As colunas de uma tabela existem num lugar só: o texto do CREATE TABLE na sqlite_schema. Uma
// pt: linha é uma lista de valores por posição, sem nome nenhum. Por isso renomear uma tabela ou
// pt: uma coluna, ou acrescentar uma no fim, é editar esse texto, e nenhuma linha muda. Só o DROP
// pt: COLUMN regrava as linhas, porque todo valor depois do removido anda uma posição para trás.

// en: A row of sqlite_schema with its rowid: [type, name, tbl_name, rootpage, sql].
// pt: Uma linha da sqlite_schema com o rowid: [type, name, tbl_name, rootpage, sql].
interface SchemaEntry {
  rowid: number;
  values: Value[];
}

function schemaEntries(pager: Pager): SchemaEntry[] {
  const out: SchemaEntry[] = [];
  const cursor = new Cursor(pager, 1);
  for (let ok = cursor.first(); ok; ok = cursor.next()) out.push({ rowid: cursor.rowid(), values: cursor.record() });
  return out;
}

// en: A row is rewritten by taking it out and putting it back with the same rowid.
// pt: Uma linha é regravada tirando e pondo de volta com o mesmo rowid.
function rewriteEntry(pager: Pager, entry: SchemaEntry): void {
  deleteRow(pager, 1, entry.rowid);
  insertRow(pager, 1, entry.rowid, entry.values);
}

// en: Every ALTER raises the schema cookie by one, like every CREATE.
// pt: Todo ALTER sobe a versão do esquema em um, como todo CREATE.
function raiseCookie(pager: Pager): void {
  const first = pager.page(1);
  putU32(first.data, Header.SCHEMA_COOKIE, getU32(first.data, Header.SCHEMA_COOKIE) + 1);
  pager.markDirty(first);
}

function sameName(a: Value, b: string): boolean {
  return typeof a === 'string' && a.toLowerCase() === b.toLowerCase();
}

// en: The text with one token swapped for another text.
// pt: O texto com um token trocado por outro texto.
function replaceToken(sql: string, token: Token, text: string): string {
  return sql.slice(0, token.at) + text + sql.slice(token.end);
}

// en: A name SQLite writes without quotes only when it is plain: letters, digits and _, not
// en: starting with a digit. A name that was quoted stays quoted.
// pt: Um nome que o SQLite escreve sem aspas só quando é simples: letras, dígitos e _, sem começar
// pt: por dígito. Um nome que estava entre aspas continua entre aspas.
function quoteName(name: string, quoted: boolean): string {
  return quoted || !/^[A-Za-z_][A-Za-z0-9_]*$/.test(name) ? `"${name.replace(/"/g, '""')}"` : name;
}

// en: The column definitions of a CREATE TABLE text, read from its tokens: what lies between the
// en: first "(" and the ")" that closes it, cut at the commas outside any other parentheses. Each
// en: one keeps its name token and where it starts and ends in the text. Cutting the text itself
// en: at commas would break on DEFAULT 'a, b'.
// pt: As definições de coluna de um texto de CREATE TABLE, lidas pelos tokens: o que fica entre o
// pt: primeiro "(" e o ")" que o fecha, cortado nas vírgulas fora de outros parênteses. Cada uma
// pt: guarda o token do nome e onde começa e termina no texto. Cortar o próprio texto nas vírgulas
// pt: quebraria num DEFAULT 'a, b'.
interface Definition {
  name: Token;
  start: number;
  end: number;
}

function definitions(sql: string): { list: Definition[]; close: number } {
  const list: Definition[] = [];
  let depth = 0;
  let piece: Token[] = [];
  const cut = () => {
    if (piece.length > 0) list.push({ name: piece[0], start: piece[0].at, end: piece[piece.length - 1].end });
    piece = [];
  };
  for (const t of tokenize(sql)) {
    const symbol = t.kind === 'symbol' ? t.text : '';
    if (symbol === '(' && depth++ === 0) continue;
    if (depth === 0) continue;
    if (symbol === ')' && --depth === 0) {
      cut();
      return { list, close: t.at };
    }
    if (symbol === ',' && depth === 1) cut();
    else piece.push(t);
  }
  throw new SQLError(`malformed CREATE TABLE: ${sql}`);
}

// en: The row of sqlite_schema that creates this table.
// pt: A linha da sqlite_schema que cria esta tabela.
function tableEntry(pager: Pager, name: string): SchemaEntry {
  const entry = schemaEntries(pager).find(e => e.values[0] === 'table' && sameName(e.values[1], name));
  if (!entry) throw new SQLError(`no such table: ${name}`);
  return entry;
}

// en: The token of a CREATE INDEX text that names the table (after ON) or the column (after "(").
// pt: O token de um texto de CREATE INDEX que nomeia a tabela (depois do ON) ou a coluna (depois do
// pt: "(").
function indexToken(sql: string, after: string): Token {
  const tokens = tokenize(sql);
  const i = tokens.findIndex(t => t.text.toUpperCase() === after && t.kind !== 'string');
  return tokens[i + 1];
}

// en: ALTER TABLE t RENAME TO new: the table row gets the new name, its CREATE TABLE text the new
// en: name in quotes, and every index of the table the new tbl_name and the new name after ON.
// en: The root page, and so every row, stays where it was.
// pt: ALTER TABLE t RENAME TO novo: a linha da tabela ganha o nome novo, o texto do CREATE TABLE o
// pt: nome novo entre aspas, e cada índice da tabela o tbl_name novo e o nome novo depois do ON. A
// pt: página raiz, e com ela todas as linhas, fica onde estava.
function renameTable(pager: Pager, table: string, to: string): void {
  const catalog = new Catalog(pager);
  const old = catalog.table(table).name;
  if ([...catalog.tables(), ...catalog.indexes()].some(o => sameName(o.name, to))) {
    throw new SQLError(`there is already another table or index with this name: ${to}`);
  }
  const quoted = quoteName(to, true);
  for (const entry of schemaEntries(pager)) {
    const [type, name, owner, , sql] = entry.values;
    if (!sameName(owner, old)) continue;
    entry.values[2] = to;
    if (type === 'table') {
      entry.values[1] = to;
      entry.values[4] = replaceToken(sql as string, tokenize(sql as string)[2], quoted);
    } else if (typeof sql === 'string') {
      entry.values[4] = replaceToken(sql, indexToken(sql, 'ON'), quoted);
    } else if (typeof name === 'string' && name.startsWith(`sqlite_autoindex_${old}_`)) {
      // en: An automatic index has no SQL, and its name carries the table's.
      // pt: Um índice automático não tem SQL, e o nome dele leva o da tabela.
      entry.values[1] = `sqlite_autoindex_${to}_${name.slice(`sqlite_autoindex_${old}_`.length)}`;
    }
    rewriteEntry(pager, entry);
  }
  raiseCookie(pager);
}

// en: ALTER TABLE t RENAME COLUMN a TO b: the name token of the column in the CREATE TABLE, and in
// en: every CREATE INDEX of the table on that column. No row changes: rows have no names.
// pt: ALTER TABLE t RENAME COLUMN a TO b: o token do nome da coluna no CREATE TABLE, e em cada
// pt: CREATE INDEX da tabela sobre essa coluna. Nenhuma linha muda: linhas não têm nomes.
function renameColumn(pager: Pager, table: string, column: string, to: string): void {
  const info = new Catalog(pager).table(table);
  const position = info.columns.findIndex(c => sameName(c.name, column));
  if (position < 0) throw new SQLError(`no such column: ${column}`);
  if (info.columns.some((c, i) => i !== position && sameName(c.name, to))) throw new SQLError(`duplicate column name: ${to}`);
  const old = info.columns[position].name;
  const write = (sql: string, token: Token) => replaceToken(sql, token, quoteName(to, sql[token.at] === '"'));
  for (const entry of schemaEntries(pager)) {
    const [type, , owner, , sql] = entry.values;
    if (!sameName(owner, info.name) || typeof sql !== 'string') continue;
    if (type === 'table') {
      const definition = definitions(sql).list.find(d => sameName(d.name.text, old))!;
      entry.values[4] = write(sql, definition.name);
    } else {
      const token = indexToken(sql, '(');
      if (!sameName(token.text, old)) continue;
      entry.values[4] = write(sql, token);
    }
    rewriteEntry(pager, entry);
  }
  raiseCookie(pager);
}

// en: ALTER TABLE t ADD COLUMN definition: the definition goes, as written, before the ")" that
// en: closes the column list. No row is touched: an old row simply has fewer values than the table
// en: has columns, and tableRow reads the missing ones as the column's DEFAULT. That is why the
// en: column cannot be the PRIMARY KEY, and why, in a STRICT table with rows, its DEFAULT must fit
// en: the column's type.
// pt: ALTER TABLE t ADD COLUMN definição: a definição entra, como foi escrita, antes do ")" que
// pt: fecha a lista de colunas. Nenhuma linha é tocada: uma linha antiga só tem menos valores do
// pt: que a tabela tem colunas, e o tableRow lê os que faltam como o DEFAULT da coluna. Por isso a
// pt: coluna não pode ser a PRIMARY KEY, e por isso, numa tabela STRICT com linhas, o DEFAULT
// pt: precisa caber no tipo da coluna.
function addColumn(pager: Pager, table: string, definition: string): void {
  const info = new Catalog(pager).table(table);
  // en: The parser reads the definition alone first, as the only column of a table.
  // pt: O parser lê a definição sozinha primeiro, como a única coluna de uma tabela.
  const alone = parse(`CREATE TABLE x(${definition})`);
  if (alone.kind !== 'create-table' || alone.columns.length !== 1) throw new SQLError(`near "${definition}": syntax error`);
  const column = alone.columns[0];
  if (column.key) throw new SQLError('Cannot add a PRIMARY KEY column');
  if (info.columns.some(c => sameName(c.name, column.name))) throw new SQLError(`duplicate column name: ${column.name}`);
  // en: The old rows will read the DEFAULT, so with rows in the table it must be a value the column
  // en: could store: storeValue converts it and, in a STRICT table, refuses what still does not fit.
  // en: Without STRICT nothing is refused. With no rows, SQLite takes any DEFAULT.
  // pt: As linhas antigas vão ler o DEFAULT, então com linhas na tabela ele precisa ser um valor que
  // pt: a coluna guardaria: o storeValue o converte e, numa tabela STRICT, recusa o que ainda não
  // pt: cabe. Sem STRICT nada é recusado. Sem linhas, o SQLite aceita qualquer DEFAULT.
  const value = column.default ?? null;
  if (value !== null && new Cursor(pager, info.root).first()) {
    try {
      storeValue({ ...info, columns: [column] }, 0, value);
    } catch {
      throw new SQLError('type mismatch on DEFAULT');
    }
  }
  const entry = tableEntry(pager, info.name);
  const sql = entry.values[4] as string;
  const close = definitions(sql).close;
  entry.values[4] = `${sql.slice(0, close)}, ${definition}${sql.slice(close)}`;
  rewriteEntry(pager, entry);
  raiseCookie(pager);
}

// en: ALTER TABLE t DROP COLUMN c: the definition leaves the text with the comma that joined it to
// en: its neighbor, and every row that has the value loses it. A row written before an ADD COLUMN
// en: may end before the dropped column and stays as it is. Returns how many rows were rewritten.
// pt: ALTER TABLE t DROP COLUMN c: a definição sai do texto com a vírgula que a ligava à vizinha, e
// pt: toda linha que tem o valor o perde. Uma linha gravada antes de um ADD COLUMN pode terminar
// pt: antes da coluna removida e fica como está. Devolve quantas linhas foram regravadas.
function dropColumn(pager: Pager, table: string, column: string): number {
  const catalog = new Catalog(pager);
  const info = catalog.table(table);
  const position = info.columns.findIndex(c => sameName(c.name, column));
  if (position < 0) throw new SQLError(`no such column: ${column}`);
  const name = info.columns[position].name;
  if (info.columns[position].key) throw new SQLError(`cannot drop PRIMARY KEY column: "${name}"`);
  if (info.columns.length === 1) throw new SQLError(`cannot drop column "${name}": no other columns exist`);
  const index = catalog.indexes().find(i => sameName(i.table, info.name) && sameName(i.column, name));
  if (index) throw new SQLError(`error in index ${index.name} after drop column: no such column: ${name}`);

  const entry = tableEntry(pager, info.name);
  const sql = entry.values[4] as string;
  const list = definitions(sql).list;
  const at = list.findIndex(d => sameName(d.name.text, name));
  // en: The comma before it goes too; the first column takes the comma after it.
  // pt: A vírgula de antes vai junto; a primeira coluna leva a vírgula de depois.
  const [from, until] = at > 0 ? [list[at - 1].end, list[at].end] : [list[0].start, list[1].start];
  entry.values[4] = sql.slice(0, from) + sql.slice(until);
  rewriteEntry(pager, entry);

  // en: Read every row first, then change: a cursor does not survive the tree changing under it.
  // pt: Primeiro lê todas as linhas, depois muda: um cursor não sobrevive à árvore mudando embaixo
  // pt: dele.
  const rows: { rowid: number; values: Value[] }[] = [];
  const cursor = new Cursor(pager, info.root);
  for (let ok = cursor.first(); ok; ok = cursor.next()) {
    const values = cursor.record();
    if (position < values.length) rows.push({ rowid: cursor.rowid(), values });
  }
  for (const row of rows) {
    row.values.splice(position, 1);
    deleteRow(pager, info.root, row.rowid);
    insertRow(pager, info.root, row.rowid, row.values);
  }
  raiseCookie(pager);
  return rows.length;
}
