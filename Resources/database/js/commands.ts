/* A camada de comandos do banco de bolso: um SQL pequeno em cima das peças. Não é peça do aluno;
   existe para o laboratório e os testes mandarem comandos de verdade às peças dele. As tabelas são
   STRICT, para o SQLite recusar os mesmos valores que este banco recusa. */

var __lang: 'en' | 'pt' = 'en';

function tr(en: string, pt: string): string {
  return __lang === 'pt' ? pt : en;
}

// "1 row inserted." e "3 rows inserted.", "1 linha inserida." e "3 linhas inseridas.".
function rowsChanged(n: number, en: string, pt: string): string {
  return n === 1 ? tr(`1 row ${en}.`, `1 linha ${pt}.`) : tr(`${n} rows ${en}.`, `${n} linhas ${pt}s.`);
}

class SQLError extends Error {}

type ColumnType = 'INTEGER' | 'REAL' | 'TEXT';

interface Column {
  name: string;
  type: ColumnType;
  /* INTEGER PRIMARY KEY: o próprio rowid, guardado como NULL no registro. */
  key: boolean;
}

interface TableInfo {
  name: string;
  root: number;
  columns: Column[];
}

interface IndexInfo {
  name: string;
  table: string;
  column: string;
  root: number;
}

interface Condition {
  column: string;
  op: '=' | '<' | '<=' | '>' | '>=';
  value: Value;
}

interface Result {
  columns: string[];
  rows: Value[][];
  /* O que mudou, para os comandos que não devolvem linhas. */
  message?: string;
  /* Como a consulta foi feita, no formato do EXPLAIN QUERY PLAN do SQLite. */
  plan?: string;
}

/* ---------- Tokens ---------- */

interface Token {
  kind: 'word' | 'number' | 'string' | 'symbol' | 'end';
  text: string;
  value?: Value;
}

function tokenize(sql: string): Token[] {
  const tokens: Token[] = [];
  const pattern = /\s+|--[^\n]*|([A-Za-z_][A-Za-z0-9_]*)|(\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|\.\d+)|'((?:[^']|'')*)'|(<=|>=|!=|<>|[(),;*=<>.-])/y;
  let at = 0;
  while (at < sql.length) {
    pattern.lastIndex = at;
    const m = pattern.exec(sql);
    if (!m) throw new SQLError(tr(`unrecognized token near "${sql.slice(at, at + 10)}"`, `símbolo desconhecido perto de "${sql.slice(at, at + 10)}"`));
    at = pattern.lastIndex;
    if (m[1] !== undefined) tokens.push({ kind: 'word', text: m[1] });
    else if (m[2] !== undefined) tokens.push({ kind: 'number', text: m[2], value: Number(m[2]) });
    else if (m[3] !== undefined) tokens.push({ kind: 'string', text: m[0], value: m[3].replace(/''/g, "'") });
    else if (m[4] !== undefined) tokens.push({ kind: 'symbol', text: m[4] });
  }
  tokens.push({ kind: 'end', text: '' });
  return tokens;
}

class Parser {
  private at = 0;
  private readonly tokens: Token[];

  constructor(sql: string) {
    this.tokens = tokenize(sql);
  }

  peek(): Token {
    return this.tokens[this.at];
  }

  is(word: string): boolean {
    const t = this.peek();
    return (t.kind === 'word' || t.kind === 'symbol') && t.text.toUpperCase() === word;
  }

  accept(word: string): boolean {
    if (!this.is(word)) return false;
    this.at++;
    return true;
  }

  expect(word: string): void {
    if (!this.accept(word)) this.fail();
  }

  name(): string {
    const t = this.peek();
    if (t.kind !== 'word') this.fail();
    this.at++;
    return t.text;
  }

  literal(): Value {
    const negative = this.accept('-');
    const t = this.peek();
    if (t.kind === 'number' || (t.kind === 'string' && !negative)) {
      this.at++;
      return negative ? -(t.value as number) : (t.value as Value);
    }
    if (!negative && this.accept('NULL')) return null;
    return this.fail();
  }

  end(): void {
    this.accept(';');
    if (this.peek().kind !== 'end') this.fail();
  }

  fail(): never {
    const t = this.peek();
    throw new SQLError(t.kind === 'end'
      ? tr('incomplete input', 'o comando termina antes da hora')
      : tr(`near "${t.text}": syntax error`, `perto de "${t.text}": erro de sintaxe`));
  }
}

/* ---------- O banco ---------- */

class Database {
  readonly disk: Disk;
  readonly pager: Pager;

  constructor(disk: Disk = new Disk(), capacity = 16) {
    this.disk = disk;
    this.pager = new Pager(disk, capacity);
  }

  /* As tabelas e os índices, lidos da sqlite_schema, que mora na b-tree da página 1. */
  schema(): { tables: TableInfo[]; indexes: IndexInfo[] } {
    const tables: TableInfo[] = [];
    const indexes: IndexInfo[] = [];
    const cursor = new Cursor(this.pager, 1);
    for (let ok = cursor.first(); ok; ok = cursor.next()) {
      const [type, name, table, root, sql] = cursor.record() as [string, string, string, number, string];
      if (type === 'table') tables.push({ name, root, columns: parseColumns(sql) });
      else if (type === 'index') indexes.push({ name, table, root, column: /\(\s*(\w+)\s*\)\s*$/.exec(sql)![1] });
    }
    return { tables, indexes };
  }

  exec(sql: string): Result {
    const p = new Parser(sql);
    let result: Result;
    if (p.accept('CREATE')) {
      result = p.accept('TABLE') ? this.createTable(p) : (p.expect('INDEX'), this.createIndex(p));
    } else if (p.accept('INSERT')) {
      result = this.insert(p);
    } else if (p.accept('SELECT')) {
      result = this.select(p);
    } else if (p.accept('DELETE')) {
      result = this.delete(p);
    } else if (p.accept('EXPLAIN')) {
      p.expect('QUERY');
      p.expect('PLAN');
      p.expect('SELECT');
      const plan = this.select(p, true).plan!;
      result = { columns: ['plan'], rows: [[plan]], plan };
    } else if (p.accept('.')) {
      result = this.dotCommand(p);
    } else {
      p.fail();
    }
    this.pager.flush();
    return result;
  }

  private table(name: string): TableInfo {
    const table = this.schema().tables.find(t => t.name.toLowerCase() === name.toLowerCase());
    if (!table) throw new SQLError(tr(`no such table: ${name}`, `a tabela ${name} não existe`));
    return table;
  }

  private addToSchema(row: Value[]): void {
    const cursor = new Cursor(this.pager, 1);
    const rowid = cursor.last() ? cursor.rowid() + 1 : 1;
    insertRow(this.pager, 1, rowid, row);
    const first = this.pager.page(1);
    putU32(first.data, Header.SCHEMA_COOKIE, getU32(first.data, Header.SCHEMA_COOKIE) + 1);
    this.pager.markDirty(first);
  }

  private createTable(p: Parser): Result {
    const name = p.name();
    const { tables, indexes } = this.schema();
    if ([...tables, ...indexes].some(t => t.name.toLowerCase() === name.toLowerCase())) {
      throw new SQLError(tr(`table ${name} already exists`, `a tabela ${name} já existe`));
    }
    p.expect('(');
    const columns: Column[] = [];
    do {
      const column = p.name();
      const type = p.name().toUpperCase();
      if (type !== 'INTEGER' && type !== 'REAL' && type !== 'TEXT') {
        throw new SQLError(tr(`unknown datatype for ${name}.${column}: "${type}"`, `tipo desconhecido em ${name}.${column}: "${type}"`));
      }
      let key = false;
      if (p.accept('PRIMARY')) {
        p.expect('KEY');
        if (type !== 'INTEGER') throw new SQLError(tr('only an INTEGER column can be the PRIMARY KEY here', 'aqui só uma coluna INTEGER pode ser a PRIMARY KEY'));
        if (columns.some(c => c.key)) throw new SQLError(tr(`table "${name}" has more than one primary key`, `a tabela "${name}" tem mais de uma chave primária`));
        key = true;
      }
      if (columns.some(c => c.name.toLowerCase() === column.toLowerCase())) {
        throw new SQLError(tr(`duplicate column name: ${column}`, `coluna repetida: ${column}`));
      }
      columns.push({ name: column, type: type as ColumnType, key });
    } while (p.accept(','));
    p.expect(')');
    p.accept('STRICT');
    p.end();

    const root = this.pager.allocate();
    root.init(PageKind.TABLE_LEAF);
    const sql = `CREATE TABLE ${name}(${columns.map(c => `${c.name} ${c.type}${c.key ? ' PRIMARY KEY' : ''}`).join(', ')}) STRICT`;
    this.addToSchema(['table', name, name, root.number, sql]);
    return { columns: [], rows: [], message: tr(`Created table ${name} on page ${root.number}.`, `Tabela ${name} criada na página ${root.number}.`) };
  }

  private createIndex(p: Parser): Result {
    const name = p.name();
    p.expect('ON');
    const table = this.table(p.name());
    p.expect('(');
    const column = p.name();
    p.expect(')');
    p.end();
    const { tables, indexes } = this.schema();
    if ([...tables, ...indexes].some(t => t.name.toLowerCase() === name.toLowerCase())) {
      throw new SQLError(tr(`index ${name} already exists`, `o índice ${name} já existe`));
    }
    const position = this.columnIndex(table, column);
    if (table.columns[position].key) {
      throw new SQLError(tr(`${column} is the rowid: the table is already ordered by it`, `${column} é o rowid: a tabela já está ordenada por ela`));
    }
    const root = this.pager.allocate();
    root.init(PageKind.INDEX_LEAF);
    const info: IndexInfo = { name, table: table.name, column: table.columns[position].name, root: root.number };
    this.fillIndex(table, info);
    this.addToSchema(['index', name, table.name, root.number, `CREATE INDEX ${name} ON ${table.name}(${info.column})`]);
    return { columns: [], rows: [], message: tr(`Created index ${name} on page ${root.number}.`, `Índice ${name} criado na página ${root.number}.`) };
  }

  private fillIndex(table: TableInfo, index: IndexInfo): void {
    const position = this.columnIndex(table, index.column);
    const cursor = new Cursor(this.pager, table.root);
    const keys: Value[][] = [];
    for (let ok = cursor.first(); ok; ok = cursor.next()) keys.push([cursor.record()[position], cursor.rowid()]);
    for (const key of keys) indexInsert(this.pager, index.root, key);
  }

  private columnIndex(table: TableInfo, name: string): number {
    const i = table.columns.findIndex(c => c.name.toLowerCase() === name.toLowerCase());
    if (i < 0) throw new SQLError(tr(`no such column: ${name}`, `a coluna ${name} não existe`));
    return i;
  }

  private insert(p: Parser): Result {
    p.expect('INTO');
    const table = this.table(p.name());
    let order = table.columns.map((_, i) => i);
    if (p.accept('(')) {
      order = [];
      do order.push(this.columnIndex(table, p.name())); while (p.accept(','));
      p.expect(')');
    }
    p.expect('VALUES');
    const rows: Value[][] = [];
    do {
      p.expect('(');
      const given: Value[] = [];
      do given.push(p.literal()); while (p.accept(','));
      p.expect(')');
      if (given.length !== order.length) {
        throw new SQLError(tr(`${given.length} values for ${order.length} columns`, `${given.length} valores para ${order.length} colunas`));
      }
      const row: Value[] = table.columns.map(() => null);
      order.forEach((column, k) => (row[column] = given[k]));
      rows.push(row);
    } while (p.accept(','));
    p.end();
    for (const row of rows) this.insertOne(table, row);
    return { columns: [], rows: [], message: rowsChanged(rows.length, 'inserted', 'inserida') };
  }

  private insertOne(table: TableInfo, row: Value[]): void {
    let rowid: number | null = null;
    table.columns.forEach((column, i) => {
      const v = row[i];
      if (column.key) {
        if (v !== null && !Number.isSafeInteger(v)) throw new SQLError(tr('datatype mismatch', 'tipo de dado incompatível'));
        rowid = v as number | null;
        row[i] = null;
        return;
      }
      const kind = v === null ? null : typeof v === 'string' ? 'TEXT' : Number.isSafeInteger(v) ? 'INTEGER' : 'REAL';
      const ok = kind === null || kind === column.type || (column.type === 'REAL' && kind === 'INTEGER');
      if (!ok) {
        throw new SQLError(tr(
          `cannot store ${kind} value in ${column.type} column ${table.name}.${column.name}`,
          `não dá para guardar um valor ${kind} na coluna ${column.type} ${table.name}.${column.name}`,
        ));
      }
    });
    if (rowid === null) {
      const cursor = new Cursor(this.pager, table.root);
      rowid = cursor.last() ? cursor.rowid() + 1 : 1;
    }
    insertRow(this.pager, table.root, rowid, row);
    for (const index of this.schema().indexes.filter(i => i.table === table.name)) {
      indexInsert(this.pager, index.root, [row[this.columnIndex(table, index.column)], rowid]);
    }
  }

  private where(p: Parser, table: TableInfo): Condition[] {
    const conditions: Condition[] = [];
    if (!p.accept('WHERE')) return conditions;
    do {
      const column = table.columns[this.columnIndex(table, p.name())].name;
      const op = ['=', '<=', '>=', '<', '>'].find(o => p.accept(o)) as Condition['op'] | undefined;
      if (!op) p.fail();
      conditions.push({ column, op, value: p.literal() });
    } while (p.accept('AND'));
    return conditions;
  }

  /* As linhas que passam no WHERE, com rowid, e o plano usado para achá-las. */
  private matching(table: TableInfo, conditions: Condition[]): { rows: { rowid: number; values: Value[] }[]; plan: string } {
    const columnOf = (name: string) => this.columnIndex(table, name);
    const keyColumn = table.columns.find(c => c.key)?.name;
    const passes = (rowid: number, values: Value[]) => conditions.every(c => {
      const v = c.column === keyColumn ? rowid : values[columnOf(c.column)];
      // Como no SQL, uma comparação com NULL nunca é verdadeira.
      if (v === null || c.value === null) return false;
      const cmp = compareValues(v, c.value);
      return c.op === '=' ? cmp === 0 : c.op === '<' ? cmp < 0 : c.op === '<=' ? cmp <= 0 : c.op === '>' ? cmp > 0 : cmp >= 0;
    });
    const rows: { rowid: number; values: Value[] }[] = [];
    const bounds = (column: string) => conditions.filter(c => c.column === column && c.value !== null);

    // Pelo rowid: a própria tabela está ordenada por ele.
    const onKey = keyColumn ? bounds(keyColumn).filter(c => typeof c.value === 'number') : [];
    if (onKey.length > 0) {
      const { low, high, plan } = range(onKey, 'rowid');
      const cursor = new Cursor(this.pager, table.root);
      for (let ok = low === null ? cursor.first() : (cursor.seek(Math.ceil(low as number)), cursor.valid); ok; ok = cursor.next()) {
        const rowid = cursor.rowid();
        if (high !== null && rowid > (high as number)) break;
        const values = cursor.record();
        if (passes(rowid, values)) rows.push({ rowid, values });
      }
      return { rows, plan: `SEARCH ${table.name} USING INTEGER PRIMARY KEY ${plan}` };
    }

    // Por um índice: as entradas estão ordenadas pelo valor, e cada uma leva ao rowid da linha.
    const index = this.schema().indexes.find(i => i.table === table.name && bounds(i.column).length > 0);
    if (index) {
      const { low, high, plan } = range(bounds(index.column), index.column);
      const cursor = new IndexCursor(this.pager, index.root);
      // NULL vem antes de tudo; sem limite de baixo, a busca começa depois deles.
      for (let ok = cursor.seek(low === null ? [] : [low]) || cursor.valid; ok; ok = cursor.next()) {
        const [value, rowid] = cursor.key() as [Value, number];
        if (value === null) continue;
        if (high !== null && compareValues(value, high) > 0) break;
        const table_ = new Cursor(this.pager, table.root);
        table_.seek(rowid);
        const values = table_.record();
        if (passes(rowid, values)) rows.push({ rowid, values });
      }
      return { rows, plan: `SEARCH ${table.name} USING INDEX ${index.name} ${plan}` };
    }

    const cursor = new Cursor(this.pager, table.root);
    for (let ok = cursor.first(); ok; ok = cursor.next()) {
      const values = cursor.record();
      if (passes(cursor.rowid(), values)) rows.push({ rowid: cursor.rowid(), values });
    }
    return { rows, plan: `SCAN ${table.name}` };
  }

  private select(p: Parser, explainOnly = false): Result {
    const wanted: string[] = [];
    if (!p.accept('*')) {
      do wanted.push(p.name()); while (p.accept(','));
    }
    p.expect('FROM');
    const table = this.table(p.name());
    const conditions = this.where(p, table);
    let limit = Infinity;
    if (p.accept('LIMIT')) limit = p.literal() as number;
    p.end();

    const columns = wanted.length > 0 ? wanted.map(w => table.columns[this.columnIndex(table, w)].name) : table.columns.map(c => c.name);
    if (explainOnly) return { columns, rows: [], plan: this.matching(table, conditions).plan };
    const { rows, plan } = this.matching(table, conditions);
    const picked = columns.map(name => this.columnIndex(table, name));
    return {
      columns,
      rows: rows.slice(0, limit).map(r => picked.map(i => (table.columns[i].key ? r.rowid : r.values[i]))),
      plan,
    };
  }

  private delete(p: Parser): Result {
    p.expect('FROM');
    const table = this.table(p.name());
    const conditions = this.where(p, table);
    p.end();
    const { rows, plan } = this.matching(table, conditions);
    const indexes = this.schema().indexes.filter(i => i.table === table.name);
    const stale = new Set<string>();
    for (const row of rows) {
      deleteRow(this.pager, table.root, row.rowid);
      for (const index of indexes) {
        if (stale.has(index.name)) continue;
        const key = [row.values[this.columnIndex(table, index.column)], row.rowid];
        if (!this.removeFromIndexLeaf(index, key)) stale.add(index.name);
      }
    }
    // Tirar uma entrada de uma página interna do índice, ou a última de uma folha, fica fora
    // deste curso: nesses casos o índice é refeito do zero.
    for (const index of indexes) if (stale.has(index.name)) this.rebuildIndex(table, index);
    return { columns: [], rows: [], plan, message: rowsChanged(rows.length, 'deleted', 'removida') };
  }

  /* Tira a entrada de uma folha do índice quando ela não é a última da folha. Falso quando isso
     não basta. Desce pelas páginas aqui mesmo, e não com o IndexCursor: como o cursor guarda a
     posição é assunto de quem o escreveu, e no laboratório ele pode ser o do aluno. */
  private removeFromIndexLeaf(index: IndexInfo, key: Value[]): boolean {
    let page = this.pager.page(index.root);
    for (;;) {
      let i = 0;
      while (i < page.cellCount && compareKeys(indexKey(page, i), key) < 0) i++;
      if (i < page.cellCount && compareKeys(indexKey(page, i), key) === 0) {
        if (!page.isLeaf || page.cellCount === 1) return false;
        this.pager.markDirty(page);
        page.removeCell(i);
        return true;
      }
      if (page.isLeaf) return false;
      page = this.pager.page(i < page.cellCount ? getU32(page.cell(i), 0) : page.rightChild);
    }
  }

  private rebuildIndex(table: TableInfo, index: IndexInfo): void {
    const pages: number[] = [];
    const walk = (n: number) => {
      const page = this.pager.page(n);
      if (n !== index.root) pages.push(n);
      if (page.isLeaf) return;
      for (let i = 0; i < page.cellCount; i++) walk(getU32(page.cell(i), 0));
      walk(page.rightChild);
    };
    walk(index.root);
    for (const n of pages) this.pager.free(n);
    const root = this.pager.page(index.root);
    root.init(PageKind.INDEX_LEAF);
    this.pager.markDirty(root);
    this.fillIndex(table, index);
  }

  /* .fill <tabela> <n>: n linhas de exemplo, para ver a árvore crescer. */
  private dotCommand(p: Parser): Result {
    const command = p.name().toLowerCase();
    if (command !== 'fill') throw new SQLError(tr(`unknown command: .${command}`, `comando desconhecido: .${command}`));
    const table = this.table(p.name());
    const count = p.literal();
    p.end();
    if (!Number.isSafeInteger(count) || (count as number) < 1 || (count as number) > 100000) {
      throw new SQLError(tr('.fill takes a number of rows from 1 to 100,000', '.fill recebe um número de linhas de 1 a 100.000'));
    }
    let seed = getU32(this.pager.page(1).data, Header.CHANGE_COUNTER) * 7919 + 17;
    const random = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
    const words = ['ana', 'bia', 'caio', 'davi', 'eva', 'fábio', 'gil', 'hugo', 'iara', 'joão', 'lia', 'malu'];
    for (let k = 0; k < (count as number); k++) {
      const row = table.columns.map(c =>
        c.key ? null
        : c.type === 'INTEGER' ? Math.floor(random() * 10000)
        : c.type === 'REAL' ? Math.round(random() * 100000) / 100
        : `${words[Math.floor(random() * words.length)]} ${Math.floor(random() * 1000)}`);
      this.insertOne(table, row);
    }
    return { columns: [], rows: [], message: rowsChanged(count, 'inserted', 'inserida') };
  }
}

/* As colunas de volta a partir do CREATE TABLE guardado na sqlite_schema. */
function parseColumns(sql: string): Column[] {
  const inside = sql.slice(sql.indexOf('(') + 1, sql.lastIndexOf(')'));
  return inside.split(',').map(part => {
    const [name, type, primary] = part.trim().split(/\s+/);
    return { name, type: type.toUpperCase() as ColumnType, key: (primary ?? '').toUpperCase() === 'PRIMARY' };
  });
}

/* O intervalo que as condições de uma coluna permitem, e como o SQLite o escreve no plano. */
function range(conditions: Condition[], column: string): { low: Value; high: Value; plan: string } {
  let low: Value = null;
  let high: Value = null;
  const parts: string[] = [];
  for (const c of conditions) {
    if (c.op === '=' || c.op === '>' || c.op === '>=') {
      if (low === null || compareValues(c.value, low) > 0) low = c.value;
    }
    if (c.op === '=' || c.op === '<' || c.op === '<=') {
      if (high === null || compareValues(c.value, high) < 0) high = c.value;
    }
  }
  if (conditions.some(c => c.op === '=')) parts.push(`${column}=?`);
  else {
    if (conditions.some(c => c.op === '>' || c.op === '>=')) parts.push(`${column}>?`);
    if (conditions.some(c => c.op === '<' || c.op === '<=')) parts.push(`${column}<?`);
  }
  return { low, high, plan: `(${parts.join(' AND ')})` };
}
