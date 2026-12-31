/* The reference pieces of part 3, the query. Each snippet between two "Checkpoint N" markers is the
   solution of a checkpoint, as in pieces.ts. They run after sql.ts, which has the types, the parser
   and the ready-made accesses. */

/* ---------- Checkpoint 9 ---------- */

// en: The catalog is the list of tables and indexes, kept inside the database itself: each one is
// en: a row of sqlite_schema, the table whose b-tree starts on page 1. A row holds the type, the
// en: name, the table it belongs to, the root page and the SQL that created it.
// pt: O catálogo é a lista de tabelas e índices, guardada dentro do próprio banco: cada um é uma
// pt: linha da sqlite_schema, a tabela cuja b-tree começa na página 1. Uma linha guarda o tipo, o
// pt: nome, a tabela a que pertence, a página raiz e o SQL que o criou.

class Catalog {
  readonly pager: Pager;

  constructor(pager: Pager) {
    this.pager = pager;
  }

  // en: Every row of sqlite_schema, in rowid order: [type, name, tbl_name, rootpage, sql].
  // pt: Todas as linhas da sqlite_schema, na ordem do rowid: [type, name, tbl_name, rootpage, sql].
  private rows(): Value[][] {
    const out: Value[][] = [];
    const cursor = new Cursor(this.pager, 1);
    for (let ok = cursor.first(); ok; ok = cursor.next()) out.push(cursor.record());
    return out;
  }

  // en: The columns come back from the stored CREATE TABLE, read again by the parser: SQLite does
  // en: the same every time it opens a file.
  // pt: As colunas voltam do CREATE TABLE guardado, lido de novo pelo parser: o SQLite faz o mesmo
  // pt: toda vez que abre um arquivo.
  tables(): TableInfo[] {
    const out: TableInfo[] = [];
    for (const [type, name, , root, sql] of this.rows()) {
      if (type !== 'table' || typeof sql !== 'string') continue;
      const statement = parse(sql);
      if (statement.kind !== 'create-table') continue;
      out.push({ name: name as string, root: root as number, columns: statement.columns, strict: statement.strict });
    }
    return out;
  }

  indexes(): IndexInfo[] {
    const out: IndexInfo[] = [];
    for (const [type, name, table, root, sql] of this.rows()) {
      if (type !== 'index' || typeof sql !== 'string') continue;
      const statement = parse(sql);
      if (statement.kind !== 'create-index') continue;
      out.push({ name: name as string, table: table as string, column: statement.column, root: root as number });
    }
    return out;
  }

  table(name: string): TableInfo {
    const table = this.tables().find(t => t.name.toLowerCase() === name.toLowerCase());
    if (!table) throw new SQLError(`no such table: ${name}`);
    return table;
  }

  // en: Names are shared between tables and indexes, and compared without case.
  // pt: Tabelas e índices dividem os nomes, comparados sem diferenciar maiúsculas.
  private taken(name: string): boolean {
    const lower = name.toLowerCase();
    return [...this.tables(), ...this.indexes()].some(t => t.name.toLowerCase() === lower);
  }

  // en: A column with no type is just its name, and STRICT goes at the end only for a STRICT table:
  // en: SQLite reads the same text back and gives the table the same rules.
  // pt: Uma coluna sem tipo é só o nome dela, e o STRICT vai no fim só numa tabela STRICT: o SQLite
  // pt: lê o mesmo texto de volta e dá à tabela as mesmas regras.
  createTable(name: string, columns: Column[], strict: boolean): TableInfo {
    if (this.taken(name)) throw new SQLError(`table ${name} already exists`);
    const root = this.pager.allocate();
    root.init(PageKind.TABLE_LEAF);
    const definitions = columns.map(c => [c.name, c.type, c.key ? 'PRIMARY KEY' : ''].filter(Boolean).join(' '));
    const sql = `CREATE TABLE ${name}(${definitions.join(', ')})${strict ? ' STRICT' : ''}`;
    this.addRow(['table', name, name, root.number, sql]);
    return { name, root: root.number, columns, strict };
  }

  createIndex(name: string, tableName: string, column: string): IndexInfo {
    const table = this.table(tableName);
    if (this.taken(name)) throw new SQLError(`index ${name} already exists`);
    const position = table.columns.findIndex(c => c.name.toLowerCase() === column.toLowerCase());
    if (position < 0) throw new SQLError(`no such column: ${column}`);
    if (table.columns[position].key) {
      throw new SQLError(`${column} is the rowid: the table is already ordered by it`);
    }
    const root = this.pager.allocate();
    root.init(PageKind.INDEX_LEAF);
    // en: The rows already in the table enter the index: [value, rowid] for each one. tableRow
    // en: fills in a field that an old, shorter record does not have.
    // pt: As linhas que a tabela já tem entram no índice: [valor, rowid] para cada uma. O tableRow
    // pt: completa o campo que um registro antigo, mais curto, não tem.
    const keys: Value[][] = [];
    const cursor = new Cursor(this.pager, table.root);
    for (let ok = cursor.first(); ok; ok = cursor.next()) keys.push([tableRow(table, cursor.rowid(), cursor.record())[position], cursor.rowid()]);
    for (const key of keys) indexInsert(this.pager, root.number, key);
    const columnName = table.columns[position].name;
    this.addRow(['index', name, table.name, root.number, `CREATE INDEX ${name} ON ${table.name}(${columnName})`]);
    return { name, table: table.name, column: columnName, root: root.number };
  }

  // en: A new row goes after the last one, and the schema cookie (byte 40) goes up: it is how
  // en: another program learns that the schema it read is out of date.
  // pt: Uma linha nova vai depois da última, e a versão do esquema (byte 40) sobe: é assim que outro
  // pt: programa fica sabendo que o esquema que ele leu ficou velho.
  private addRow(row: Value[]): void {
    const cursor = new Cursor(this.pager, 1);
    const rowid = cursor.last() ? cursor.rowid() + 1 : 1;
    insertRow(this.pager, 1, rowid, row);
    const first = this.pager.page(1);
    putU32(first.data, Header.SCHEMA_COOKIE, getU32(first.data, Header.SCHEMA_COOKIE) + 1);
    this.pager.markDirty(first);
  }
}

/* ---------- Checkpoint 10 ---------- */

// en: A query runs as a tree of operators. Each one hands out rows one at a time: open() starts,
// en: next() returns the next row or null, close() lets go. NULL means "unknown", so a condition
// en: has three possible values: true (1), false (0) and unknown (NULL).
// pt: Uma consulta roda como uma árvore de operadores. Cada um entrega linhas uma de cada vez:
// pt: open() começa, next() devolve a próxima linha ou null, close() solta. NULL quer dizer
// pt: "desconhecido", e uma condição tem três valores possíveis: verdadeiro (1), falso (0) e
// pt: desconhecido (NULL).

function asNumber(v: Value): number {
  return typeof v === 'number' ? v : parseFloat(v as string) || 0;
}

function evaluate(expr: Expr, row: Row): Value {
  switch (expr.kind) {
    case 'literal':
      return expr.value;
    case 'column':
      return row[expr.index];
    case 'negate': {
      const v = evaluate(expr.arg, row);
      return v === null ? null : -asNumber(v);
    }
    case 'not': {
      const t = truth(evaluate(expr.arg, row));
      return t === null ? null : t ? 0 : 1;
    }
    case 'isnull':
      // en: IS NULL is never unknown.
      // pt: IS NULL nunca é desconhecido.
      return (evaluate(expr.arg, row) === null) !== expr.not ? 1 : 0;
    case 'binary':
      return binary(expr.op, evaluate(expr.left, row), evaluate(expr.right, row));
    case 'aggregate':
      throw new Error('evaluate: an aggregate is computed by GroupBy');
  }
}

function binary(op: BinaryOp, a: Value, b: Value): Value {
  if (op === 'AND') {
    const x = truth(a);
    const y = truth(b);
    // en: False wins over unknown: false AND anything is false.
    // pt: Falso ganha do desconhecido: falso AND qualquer coisa é falso.
    if (x === false || y === false) return 0;
    return x === null || y === null ? null : 1;
  }
  if (op === 'OR') {
    const x = truth(a);
    const y = truth(b);
    if (x === true || y === true) return 1;
    return x === null || y === null ? null : 0;
  }
  // en: Any other operator with an unknown side is unknown.
  // pt: Qualquer outro operador com um lado desconhecido dá desconhecido.
  if (a === null || b === null) return null;
  switch (op) {
    case '=': return compareValues(a, b) === 0 ? 1 : 0;
    case '<>': return compareValues(a, b) !== 0 ? 1 : 0;
    case '<': return compareValues(a, b) < 0 ? 1 : 0;
    case '<=': return compareValues(a, b) <= 0 ? 1 : 0;
    case '>': return compareValues(a, b) > 0 ? 1 : 0;
    case '>=': return compareValues(a, b) >= 0 ? 1 : 0;
  }
  const x = asNumber(a);
  const y = asNumber(b);
  switch (op) {
    case '+': return x + y;
    case '-': return x - y;
    case '*': return x * y;
    default:
      // en: Division by zero is NULL, and two integers divide into an integer.
      // pt: Divisão por zero é NULL, e dois inteiros dividem em inteiro.
      if (y === 0) return null;
      return Number.isInteger(x) && Number.isInteger(y) ? Math.trunc(x / y) : x / y;
  }
}

// en: Keeps the rows whose condition is true; false and unknown both drop the row.
// pt: Fica com as linhas cuja condição é verdadeira; falso e desconhecido descartam a linha.
class Filter implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly predicate: Expr) {
    this.columns = child.columns;
  }

  open(): void {
    this.child.open();
  }

  next(): Row | null {
    for (let row = this.child.next(); row; row = this.child.next()) {
      if (truth(evaluate(this.predicate, row)) === true) return row;
    }
    return null;
  }

  close(): void {
    this.child.close();
  }
}

class Project implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly exprs: Expr[], names: string[]) {
    this.columns = names.map(name => ({ table: '', name }));
  }

  open(): void {
    this.child.open();
  }

  next(): Row | null {
    const row = this.child.next();
    return row && this.exprs.map(e => evaluate(e, row));
  }

  close(): void {
    this.child.close();
  }
}

// en: Sorting needs every row before handing out the first: open() reads them all.
// pt: Ordenar precisa de todas as linhas antes de entregar a primeira: open() lê todas.
class Sort implements Operator {
  readonly columns: ColumnRef[];
  private rows: Row[] = [];
  private at = 0;

  constructor(readonly child: Operator, readonly keys: OrderTerm[]) {
    this.columns = child.columns;
  }

  open(): void {
    this.child.open();
    const decorated: { row: Row; key: Value[] }[] = [];
    for (let row = this.child.next(); row; row = this.child.next()) {
      decorated.push({ row, key: this.keys.map(k => evaluate(k.expr, row)) });
    }
    // en: Array.prototype.sort is stable: equal keys keep the order they came in.
    // pt: O sort do JavaScript é estável: chaves iguais ficam na ordem em que chegaram.
    decorated.sort((a, b) => {
      for (let i = 0; i < this.keys.length; i++) {
        const c = compareValues(a.key[i], b.key[i]);
        if (c !== 0) return this.keys[i].desc ? -c : c;
      }
      return 0;
    });
    this.rows = decorated.map(d => d.row);
    this.at = 0;
  }

  next(): Row | null {
    return this.at < this.rows.length ? this.rows[this.at++] : null;
  }

  close(): void {
    this.rows = [];
    this.child.close();
  }
}

// en: Stops asking for rows once it has enough: under it, nobody reads a page more than needed.
// pt: Para de pedir linhas quando já tem o bastante: abaixo dele, ninguém lê uma página a mais.
class Limit implements Operator {
  readonly columns: ColumnRef[];
  private given = 0;

  constructor(readonly child: Operator, readonly count: number) {
    this.columns = child.columns;
  }

  open(): void {
    this.child.open();
    this.given = 0;
  }

  next(): Row | null {
    if (this.given >= this.count) return null;
    const row = this.child.next();
    if (row) this.given++;
    return row;
  }

  close(): void {
    this.child.close();
  }
}

/* ---------- Checkpoint 11 ---------- */

// en: A join combines each row from outside with the matching rows inside. A nested loop reads the
// en: inside again for every row outside; a hash join reads it once into a hash table and looks
// en: each outside row up in it. Grouping also reads everything once and keeps one entry per group.
// pt: Uma junção combina cada linha de fora com as linhas de dentro que batem. O laço lê o lado de
// pt: dentro de novo para cada linha de fora; a junção por hash lê uma vez só, para uma tabela de
// pt: hash, e procura nela cada linha de fora. Agrupar também lê tudo uma vez e guarda uma entrada
// pt: por grupo.

class NestedLoopJoin implements Operator {
  readonly columns: ColumnRef[];
  private current: Row | null = null;

  constructor(readonly outer: Operator, readonly inner: Operator, readonly on: Expr | null) {
    this.columns = [...outer.columns, ...inner.columns];
  }

  open(): void {
    this.outer.open();
    this.current = null;
  }

  next(): Row | null {
    for (;;) {
      if (this.current) {
        for (let r = this.inner.next(); r; r = this.inner.next()) {
          const row = [...this.current, ...r];
          if (this.on === null || truth(evaluate(this.on, row)) === true) return row;
        }
      }
      this.current = this.outer.next();
      if (!this.current) return null;
      // en: The inside starts over for each row outside.
      // pt: O lado de dentro recomeça para cada linha de fora.
      this.inner.open();
    }
  }

  close(): void {
    this.outer.close();
    this.inner.close();
    this.current = null;
  }
}

// en: The key in the hash table. NULL never matches, so it has no key; 1 and 1.0 are the same
// en: number, and the number 1 is not the text '1'.
// pt: A chave na tabela de hash. NULL nunca bate, então não tem chave; 1 e 1.0 são o mesmo número,
// pt: e o número 1 não é o texto '1'.
function hashKey(v: Value): string | null {
  if (v === null) return null;
  return typeof v === 'number' ? 'n' + v : 's' + v;
}

class HashJoin implements Operator {
  readonly columns: ColumnRef[];
  private table = new Map<string, Row[]>();
  private current: Row | null = null;
  private matches: Row[] = [];
  private at = 0;

  constructor(readonly outer: Operator, readonly inner: Operator, readonly outerKey: Expr, readonly innerKey: Expr) {
    this.columns = [...outer.columns, ...inner.columns];
  }

  open(): void {
    this.table = new Map();
    this.inner.open();
    for (let r = this.inner.next(); r; r = this.inner.next()) {
      const key = hashKey(evaluate(this.innerKey, r));
      if (key === null) continue;
      const list = this.table.get(key);
      if (list) list.push(r);
      else this.table.set(key, [r]);
    }
    this.inner.close();
    this.outer.open();
    this.current = null;
    this.matches = [];
    this.at = 0;
  }

  next(): Row | null {
    for (;;) {
      if (this.current && this.at < this.matches.length) return [...this.current, ...this.matches[this.at++]];
      this.current = this.outer.next();
      if (!this.current) return null;
      const key = hashKey(evaluate(this.outerKey, this.current));
      this.matches = key === null ? [] : this.table.get(key) ?? [];
      this.at = 0;
    }
  }

  close(): void {
    this.outer.close();
    this.table = new Map();
  }
}

interface AggregateState {
  count: number;
  sum: number;
  best: Value;
}

function finish(fn: AggregateFn, s: AggregateState): Value {
  switch (fn) {
    case 'count': return s.count;
    case 'sum': return s.count === 0 ? null : s.sum;
    case 'avg': return s.count === 0 ? null : s.sum / s.count;
    default: return s.best;
  }
}

// en: One output row per group: the key values, then one value per aggregate. The groups come out
// en: in key order. Without keys, the whole input is one group, even when it is empty.
// pt: Uma linha por grupo: os valores da chave, depois um valor por agregação. Os grupos saem na
// pt: ordem da chave. Sem chave, a entrada inteira é um grupo só, mesmo vazia.
class GroupBy implements Operator {
  readonly columns: ColumnRef[];
  private rows: Row[] = [];
  private at = 0;

  constructor(readonly child: Operator, readonly keys: Expr[], readonly aggregates: Aggregate[]) {
    this.columns = [
      ...keys.map((k, i) => ({ table: '', name: k.kind === 'column' ? k.name : `key${i + 1}` })),
      ...aggregates.map(a => ({ table: '', name: `${a.fn}(${a.arg ? (a.arg.kind === 'column' ? a.arg.name : '…') : '*'})` })),
    ];
  }

  open(): void {
    const groups = new Map<string, { key: Value[]; states: AggregateState[] }>();
    const fresh = () => this.aggregates.map(() => ({ count: 0, sum: 0, best: null as Value }));
    if (this.keys.length === 0) groups.set('[]', { key: [], states: fresh() });
    this.child.open();
    for (let row = this.child.next(); row; row = this.child.next()) {
      const key = this.keys.map(k => evaluate(k, row));
      // en: JSON tells 1 from '1' and puts every NULL in the same group, as GROUP BY does.
      // pt: O JSON separa 1 de '1' e põe todo NULL no mesmo grupo, como o GROUP BY faz.
      const id = JSON.stringify(key);
      let group = groups.get(id);
      if (!group) groups.set(id, (group = { key, states: fresh() }));
      this.aggregates.forEach((a, i) => {
        const s = group!.states[i];
        if (a.arg === null) {
          s.count++;
          return;
        }
        const v = evaluate(a.arg, row);
        if (v === null) return;
        s.count++;
        s.sum += typeof v === 'number' ? v : parseFloat(v) || 0;
        if (s.best === null || (a.fn === 'min' ? compareValues(v, s.best) < 0 : compareValues(v, s.best) > 0)) s.best = v;
      });
    }
    this.child.close();
    this.rows = [...groups.values()]
      .sort((a, b) => compareKeys(a.key, b.key))
      .map(g => [...g.key, ...this.aggregates.map((a, i) => finish(a.fn, g.states[i]))]);
    this.at = 0;
  }

  next(): Row | null {
    return this.at < this.rows.length ? this.rows[this.at++] : null;
  }

  close(): void {
    this.rows = [];
  }
}

/* ---------- Checkpoint 12 ---------- */

// en: The planner decides how to read each table: the whole table in rowid order, a range of
// en: rowids, or a range of an index followed by a lookup of each row. A smaller range reads fewer
// en: pages. SQLite compares estimated costs; these are fixed rules that agree with it in the simple cases.
// pt: O planner decide como ler cada tabela: a tabela inteira na ordem do rowid, um intervalo de
// pt: rowids, ou um intervalo de um índice seguido da busca de cada linha. Um intervalo menor lê
// pt: menos páginas. O SQLite compara custos estimados; estas são regras fixas que concordam com ele nos casos simples.

type Comparison = '=' | '<' | '<=' | '>' | '>=';

// en: A term the access can use: a column compared with a literal, on either side, or a column
// en: IS NULL, which an index finds like an equality with NULL.
// pt: Um termo que o acesso pode usar: uma coluna comparada com um literal, de qualquer lado, ou
// pt: uma coluna IS NULL, que um índice acha como uma igualdade com NULL.
function sargable(term: Expr): { column: number; op: Comparison; value: Value; isNull: boolean } | null {
  if (term.kind === 'isnull' && !term.not && term.arg.kind === 'column') {
    return { column: term.arg.index, op: '=', value: null, isNull: true };
  }
  const flip: Record<string, Comparison> = { '=': '=', '<': '>', '<=': '>=', '>': '<', '>=': '<=' };
  if (term.kind !== 'binary' || !(term.op in flip)) return null;
  if (term.left.kind === 'column' && term.right.kind === 'literal') {
    return { column: term.left.index, op: term.op as Comparison, value: term.right.value, isNull: false };
  }
  if (term.right.kind === 'column' && term.left.kind === 'literal') {
    return { column: term.right.index, op: flip[term.op], value: term.left.value, isNull: false };
  }
  return null;
}

// en: The tightest low and high bound the terms allow. On a tie, the strict one wins.
// pt: O menor intervalo que os termos permitem. No empate, o estrito ganha.
function bounds(terms: { op: Comparison; value: Value }[]): { low: Bound | null; high: Bound | null } {
  let low: Bound | null = null;
  let high: Bound | null = null;
  for (const t of terms) {
    if (t.op === '=' || t.op === '>' || t.op === '>=') {
      const b = { value: t.value, inclusive: t.op !== '>' };
      const c = low ? compareValues(b.value, low.value) : 1;
      if (c > 0 || (c === 0 && !b.inclusive)) low = b;
    }
    if (t.op === '=' || t.op === '<' || t.op === '<=') {
      const b = { value: t.value, inclusive: t.op !== '<' };
      const c = high ? compareValues(b.value, high.value) : -1;
      if (c < 0 || (c === 0 && !b.inclusive)) high = b;
    }
  }
  return { low, high };
}

// en: "(rowid=?)", "(name>? AND name<?)": how EXPLAIN QUERY PLAN writes a range.
// pt: "(rowid=?)", "(name>? AND name<?)": como o EXPLAIN QUERY PLAN escreve um intervalo.
function rangeText(name: string, terms: { op: Comparison }[]): string {
  if (terms.some(t => t.op === '=')) return `(${name}=?)`;
  const parts: string[] = [];
  if (terms.some(t => t.op === '>' || t.op === '>=')) parts.push(`${name}>?`);
  if (terms.some(t => t.op === '<' || t.op === '<=')) parts.push(`${name}<?`);
  return `(${parts.join(' AND ')})`;
}

function planAccess(source: Source, terms: Expr[], needed: number[], orderBy: OrderTerm[]): Access {
  const { table, alias } = source;
  // en: Between two indexes that serve equally well, SQLite takes the one created last.
  // pt: Entre dois índices que servem igualmente bem, o SQLite fica com o criado por último.
  const indexes = [...source.indexes].reverse();
  const key = table.columns.findIndex(c => c.key);
  const position = (index: IndexInfo) => table.columns.findIndex(c => c.name.toLowerCase() === index.column.toLowerCase());
  // en: A comparison with NULL is never true: it narrows nothing. IS NULL does.
  // pt: Uma comparação com NULL nunca é verdadeira: não estreita nada. IS NULL estreita.
  const usable = terms.map(sargable).filter((t): t is NonNullable<typeof t> => t !== null && (t.value !== null || t.isNull));
  const on = (column: number) => usable.filter(t => t.column === column);
  // en: The index has every column the query reads: its own and the rowid.
  // pt: O índice tem toda coluna que a consulta lê: a dele e o rowid.
  const covers = (index: IndexInfo) => needed.every(i => i === key || i === position(index));
  const ascending = (k: number, column: number) =>
    orderBy.length > k && !orderBy[k].desc && orderBy[k].expr.kind === 'column' && orderBy[k].expr.index === column;
  // en: ORDER BY column, or column then rowid: the order of an index's entries.
  // pt: ORDER BY coluna, ou coluna e depois rowid: a ordem das entradas de um índice.
  const sortedBy = (column: number) =>
    ascending(0, column) && (orderBy.length === 1 || (orderBy.length === 2 && key >= 0 && ascending(1, key)));
  const unsorted = orderBy.length === 0;

  // en: 1. A range of rowids: the table itself is ordered by them.
  // pt: 1. Um intervalo de rowids: a própria tabela está ordenada por eles.
  const onKey = key >= 0 ? on(key).filter(t => typeof t.value === 'number') : [];
  if (onKey.length > 0) {
    return {
      kind: 'rowid', index: null, ...bounds(onKey), covering: false,
      ordered: unsorted || sortedBy(key),
      explain: `SEARCH ${alias} USING INTEGER PRIMARY KEY ${rangeText('rowid', onKey)}`,
    };
  }

  // en: 2. An index with an equality, or else 3. an index with a range.
  // pt: 2. Um índice com uma igualdade, ou então 3. um índice com um intervalo.
  const chosen = indexes.find(i => on(position(i)).some(t => t.op === '=')) ?? indexes.find(i => on(position(i)).length > 0);
  if (chosen) {
    const terms = on(position(chosen));
    const covering = covers(chosen);
    // en: Entries with the same value are in rowid order.
    // pt: Entradas com o mesmo valor estão na ordem do rowid.
    const equal = terms.some(t => t.op === '=');
    return {
      kind: 'index', index: chosen, ...bounds(terms), covering,
      ordered: unsorted || sortedBy(position(chosen)) || (equal && orderBy.length === 1 && ascending(0, key)),
      explain: `SEARCH ${alias} USING ${covering ? 'COVERING ' : ''}INDEX ${chosen.name} ${rangeText(chosen.column, terms)}`,
    };
  }

  // en: 4. No range: an index already in the order of ORDER BY saves the sort.
  // pt: 4. Sem intervalo: um índice que já está na ordem do ORDER BY poupa a ordenação.
  const sorter = indexes.find(i => sortedBy(position(i)));
  if (sorter) {
    const covering = covers(sorter);
    return {
      kind: 'index', index: sorter, low: null, high: null, covering, ordered: true,
      explain: `SCAN ${alias} USING ${covering ? 'COVERING ' : ''}INDEX ${sorter.name}`,
    };
  }

  // en: 5. An index that covers the query is smaller to read than the table.
  // pt: 5. Um índice que cobre a consulta é menor de ler do que a tabela.
  const narrow = unsorted ? indexes.find(covers) : undefined;
  if (narrow) {
    return {
      kind: 'index', index: narrow, low: null, high: null, covering: true, ordered: true,
      explain: `SCAN ${alias} USING COVERING INDEX ${narrow.name}`,
    };
  }

  // en: 6. The whole table, in rowid order.
  // pt: 6. A tabela inteira, na ordem do rowid.
  return { kind: 'scan', index: null, low: null, high: null, covering: false, ordered: unsorted || sortedBy(key), explain: `SCAN ${alias}` };
}

// en: The table inside a join: by its rowid, by an index on the column, by a hash table, or, with
// en: no equality to use, the whole table again for every row outside.
// pt: A tabela de dentro de uma junção: pelo rowid, por um índice na coluna, por uma tabela de
// pt: hash, ou, sem igualdade que sirva, a tabela inteira de novo para cada linha de fora.
function planJoin(source: Source, on: Expr | null, outerWidth: number): JoinPlan {
  const { table, alias, indexes } = source;
  const key = table.columns.findIndex(c => c.key);
  // en: Equalities between a column outside and a column of this table.
  // pt: Igualdades entre uma coluna de fora e uma coluna desta tabela.
  const pairs: { outer: Expr; inner: number }[] = [];
  for (const term of conjuncts(on)) {
    if (term.kind !== 'binary' || term.op !== '=' || term.left.kind !== 'column' || term.right.kind !== 'column') continue;
    const [a, b] = [term.left, term.right];
    if (a.index < outerWidth && b.index >= outerWidth) pairs.push({ outer: a, inner: b.index - outerWidth });
    else if (b.index < outerWidth && a.index >= outerWidth) pairs.push({ outer: b, inner: a.index - outerWidth });
  }
  const byKey = pairs.find(p => p.inner === key);
  if (byKey) {
    return { kind: 'rowid', index: null, outerKey: byKey.outer, innerColumn: key, explain: `SEARCH ${alias} USING INTEGER PRIMARY KEY (rowid=?)` };
  }
  for (const p of pairs) {
    const index = indexes.find(i => i.column.toLowerCase() === table.columns[p.inner].name.toLowerCase());
    if (index) {
      return { kind: 'index', index, outerKey: p.outer, innerColumn: p.inner, explain: `SEARCH ${alias} USING INDEX ${index.name} (${index.column}=?)` };
    }
  }
  if (pairs.length > 0) {
    const p = pairs[0];
    return { kind: 'hash', index: null, outerKey: p.outer, innerColumn: p.inner, explain: `SEARCH ${alias} USING HASH TABLE (${table.columns[p.inner].name}=?)` };
  }
  return { kind: 'loop', index: null, outerKey: null, innerColumn: -1, explain: `SCAN ${alias}` };
}
