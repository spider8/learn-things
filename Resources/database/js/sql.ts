/* The ready-made SQL: the tokens, the parser, the binding of names to row positions, the tree
   accesses and the building of a query. Not a learner piece; it calls the part 3 pieces (the
   catalog, the operators, the joins and the planner) by name, and in the pocket Database they can
   be the learner's. */

var __lang: 'en' | 'pt' = 'en';

/* What a command said, in both languages, while the lab runs it: the history stays on screen when
   the language changes. */
var __said: [string, string][] | null = null;

/* `text`, which came out in the current language, in the other one. */
function inOtherLanguage(text: string): string {
  const pt = __lang === 'pt';
  for (const said of __said ?? []) text = text.replace(said[pt ? 1 : 0], () => said[pt ? 0 : 1]);
  return text;
}

function tr(en: string, pt: string): string {
  __said?.push([en, pt]);
  return __lang === 'pt' ? pt : en;
}

// The learner's pieces answer with SQLite's messages, in English; the lab translates them here.
const LOCALIZED: [RegExp, string][] = [
  [/^no such table: (.+)$/, 'a tabela $1 não existe'],
  [/^no such column: (.+)$/, 'a coluna $1 não existe'],
  [/^table (.+) already exists$/, 'a tabela $1 já existe'],
  [/^index (.+) already exists$/, 'o índice $1 já existe'],
  [/^(.+) is the rowid: the table is already ordered by it$/, '$1 é o rowid: a tabela já está ordenada por ela'],
  [/^cannot store (\w+) value in (\w+) column (.+)$/, 'não dá para guardar um valor $1 na coluna $2 $3'],
  [/^UNIQUE constraint failed: rowid (.+)$/, 'já existe uma linha com o rowid $1 (UNIQUE constraint failed)'],
  [/^insertRow: row too large for one page$/, 'a linha não cabe numa página'],
  [/^indexInsert: key too large for an index page$/, 'a chave não cabe numa página de índice'],
  [/^datatype mismatch$/, 'tipo de dado incompatível'],
  [/^there is already another table or index with this name: (.+)$/, 'já existe outra tabela ou índice com o nome $1'],
  [/^duplicate column name: (.+)$/, 'coluna repetida: $1'],
  [/^Cannot add a PRIMARY KEY column$/, 'não dá para acrescentar uma coluna PRIMARY KEY'],
  [/^type mismatch on DEFAULT$/, 'o DEFAULT não é do tipo da coluna'],
  [/^cannot drop PRIMARY KEY column: (.+)$/, 'não dá para remover a coluna PRIMARY KEY $1'],
  [/^cannot drop column (.+): no other columns exist$/, 'não dá para remover a coluna $1: ela é a única da tabela'],
  [/^error in index (.+) after drop column: no such column: (.+)$/, 'o índice $1 usa a coluna $2, e a coluna não pode sair enquanto ele existir'],
];

function localize(message: string): string {
  for (const [pattern, pt] of LOCALIZED) {
    if (pattern.test(message)) return tr(message, message.replace(pattern, pt));
  }
  return message;
}

class SQLError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'SQLError';
  }
}

interface Column {
  name: string;
  /* The type as declared ('INTEGER', 'VARCHAR(20)', 'DOUBLE PRECISION'), or '' with no type. */
  type: string;
  /* INTEGER PRIMARY KEY: the rowid itself, stored as NULL in the record. */
  key: boolean;
  /* The DEFAULT, when the column has one. It is the value of a row written before an ALTER TABLE
     ADD COLUMN, which lacks the field, and of an INSERT that does not name the column. */
  default?: Value;
}

interface TableInfo {
  name: string;
  root: number;
  columns: Column[];
  /* Created with STRICT: each column only accepts values of its type. */
  strict: boolean;
}

/* A column's affinity: the type it prefers to store (checkpoint 17). */
type Affinity = 'INTEGER' | 'REAL' | 'NUMERIC' | 'TEXT' | 'BLOB';

interface IndexInfo {
  name: string;
  table: string;
  column: string;
  root: number;
}

type AggregateFn = 'count' | 'sum' | 'min' | 'max' | 'avg';
type BinaryOp = '=' | '<>' | '<' | '<=' | '>' | '>=' | 'AND' | 'OR' | '+' | '-' | '*' | '/';

/* An expression. After binding, `index` is the column's position in the row; before that, -1. */
type Expr =
  | { kind: 'literal'; value: Value }
  | { kind: 'column'; table: string | null; name: string; index: number }
  | { kind: 'not'; arg: Expr }
  | { kind: 'negate'; arg: Expr }
  | { kind: 'binary'; op: BinaryOp; left: Expr; right: Expr }
  | { kind: 'isnull'; arg: Expr; not: boolean }
  | { kind: 'aggregate'; fn: AggregateFn; arg: Expr | null };

type Row = Value[];

/* Where each column of the row an operator returns comes from. */
interface ColumnRef {
  table: string;
  name: string;
}

/* An operator: returns rows one at a time. open() starts (or restarts) from the beginning. */
interface Operator {
  readonly columns: ColumnRef[];
  open(): void;
  next(): Row | null;
  close(): void;
}

interface OrderTerm {
  expr: Expr;
  desc: boolean;
}

interface Aggregate {
  fn: AggregateFn;
  arg: Expr | null;
}

/* One side of a range: the value and whether it is included itself. */
interface Bound {
  value: Value;
  inclusive: boolean;
}

/* How the planner decided to read a table. */
interface Access {
  kind: 'scan' | 'rowid' | 'index';
  index: IndexInfo | null;
  low: Bound | null;
  high: Bound | null;
  /* The index has everything the query reads from the table: the table is not even opened. */
  covering: boolean;
  /* The rows already come out in ORDER BY order. */
  ordered: boolean;
  explain: string;
}

/* How the planner decided to join the next table to the rows already produced. */
interface JoinPlan {
  kind: 'rowid' | 'index' | 'hash' | 'loop';
  index: IndexInfo | null;
  /* The outer side's expression (in the outer row positions) that looks up the inner one. */
  outerKey: Expr | null;
  /* The inner table's column that the equality uses, at its position in the table; -1 in the loop. */
  innerColumn: number;
  explain: string;
}

/* A table of the query: the catalog information, the name the query uses and its indexes. */
interface Source {
  table: TableInfo;
  alias: string;
  indexes: IndexInfo[];
}

/* ---------- Commands ---------- */

interface SelectStatement {
  kind: 'select';
  /* null is the *. */
  items: { expr: Expr; name: string }[] | null;
  from: { table: string; alias: string }[];
  /* on[i] links from[i] to the previous ones; on[0] is always null. */
  on: (Expr | null)[];
  where: Expr | null;
  groupBy: Expr[];
  orderBy: OrderTerm[];
  limit: number | null;
}

type Statement =
  | { kind: 'create-table'; name: string; columns: Column[]; strict: boolean }
  | { kind: 'create-index'; name: string; table: string; column: string }
  | { kind: 'insert'; table: string; columns: string[] | null; rows: Expr[][] }
  | SelectStatement
  | { kind: 'update'; table: string; set: { column: string; expr: Expr }[]; where: Expr | null }
  | { kind: 'delete'; table: string; where: Expr | null }
  | { kind: 'explain'; select: SelectStatement }
  | { kind: 'begin' }
  | { kind: 'commit' }
  | { kind: 'rollback' }
  | { kind: 'pragma'; name: string; value: string | null }
  | { kind: 'fill'; table: string; count: number }
  | { kind: 'rename-table'; table: string; to: string }
  | { kind: 'rename-column'; table: string; column: string; to: string }
  /* The column definition as written: SQLite copies it into the stored CREATE TABLE. */
  | { kind: 'add-column'; table: string; definition: string }
  | { kind: 'drop-column'; table: string; column: string };

/* ---------- Tokens ---------- */

interface Token {
  kind: 'word' | 'number' | 'string' | 'symbol' | 'end';
  text: string;
  value?: Value;
  at: number;
  end: number;
}

function tokenize(sql: string): Token[] {
  const tokens: Token[] = [];
  const pattern = /\s+|--[^\n]*|([A-Za-z_][A-Za-z0-9_]*)|(\d+(?:\.\d*)?(?:[eE][-+]?\d+)?|\.\d+)|'((?:[^']|'')*)'|"((?:[^"]|"")*)"|(<=|>=|!=|<>|==|[(),;*=<>.+\-/])/y;
  let at = 0;
  while (at < sql.length) {
    pattern.lastIndex = at;
    const m = pattern.exec(sql);
    if (!m && (sql[at] === "'" || sql[at] === '"')) {
      throw new SQLError(tr(`the text that starts at ${sql.slice(at, at + 10)} has no closing quote`, `falta a aspa que fecha o texto que começa em ${sql.slice(at, at + 10)}`));
    }
    if (!m) throw new SQLError(tr(`unrecognized token: "${sql.slice(at, at + 10)}"`, `símbolo desconhecido: "${sql.slice(at, at + 10)}"`));
    const start = at;
    at = pattern.lastIndex;
    if (m[1] !== undefined) tokens.push({ kind: 'word', text: m[1], at: start, end: at });
    else if (m[2] !== undefined) tokens.push({ kind: 'number', text: m[2], value: Number(m[2]), at: start, end: at });
    else if (m[3] !== undefined) tokens.push({ kind: 'string', text: m[0], value: m[3].replace(/''/g, "'"), at: start, end: at });
    else if (m[4] !== undefined) tokens.push({ kind: 'word', text: m[4].replace(/""/g, '"'), at: start, end: at });
    else if (m[5] !== undefined) tokens.push({ kind: 'symbol', text: m[5], at: start, end: at });
  }
  tokens.push({ kind: 'end', text: '', at: sql.length, end: sql.length });
  return tokens;
}

/* The types of a STRICT table. */
var STRICT_TYPES = ['INT', 'INTEGER', 'REAL', 'TEXT', 'BLOB', 'ANY'];

/* Words that cannot be the alias of a column or a table without AS. */
var KEYWORDS = new Set(['FROM', 'WHERE', 'GROUP', 'ORDER', 'LIMIT', 'JOIN', 'INNER', 'ON', 'AND', 'OR', 'NOT', 'AS', 'BY',
  'ASC', 'DESC', 'IS', 'NULL', 'SET', 'VALUES', 'SELECT', 'INSERT', 'UPDATE', 'DELETE', 'CREATE', 'TABLE', 'INDEX', 'INTO']);

/* SQL that SQLite accepts and this database does not: the error says so instead of blaming the syntax. */
var UNSUPPORTED = new Set(['DROP', 'VACUUM', 'REPLACE', 'WITH', 'SAVEPOINT', 'RELEASE', 'ATTACH', 'DETACH', 'ANALYZE', 'REINDEX',
  'VIEW', 'TRIGGER', 'UNIQUE', 'TEMP', 'TEMPORARY', 'VIRTUAL', 'IF', 'IMMEDIATE', 'EXCLUSIVE', 'DEFERRED', 'DISTINCT', 'LEFT', 'RIGHT',
  'FULL', 'CROSS', 'NATURAL', 'USING', 'UNION', 'INTERSECT', 'EXCEPT', 'HAVING', 'OFFSET', 'LIKE', 'GLOB', 'IN', 'BETWEEN', 'EXISTS',
  'CASE', 'CAST', 'COLLATE', 'OVER', 'RETURNING']);

/* Among these, the ones that come where an alias could come: `a LEFT JOIN b` is not table a with
   the alias LEFT. */
var NOT_ALIAS = new Set(['LEFT', 'RIGHT', 'FULL', 'CROSS', 'NATURAL', 'USING', 'UNION', 'INTERSECT', 'EXCEPT', 'HAVING', 'OFFSET',
  'LIKE', 'GLOB', 'IN', 'BETWEEN', 'COLLATE', 'RETURNING']);

class Parser {
  private at = 0;
  private readonly tokens: Token[];

  constructor(readonly sql: string) {
    this.tokens = tokenize(sql);
  }

  peek(ahead = 0): Token {
    return this.tokens[Math.min(this.at + ahead, this.tokens.length - 1)];
  }

  is(word: string, ahead = 0): boolean {
    const t = this.peek(ahead);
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

  /* An optional alias: AS name, or a name that is not a keyword. */
  alias(): string | null {
    if (this.accept('AS')) return this.name();
    const t = this.peek();
    const word = t.text.toUpperCase();
    if (t.kind === 'word' && !KEYWORDS.has(word) && !NOT_ALIAS.has(word)) return this.name();
    return null;
  }

  /* The count for .fill, which is not SQL: accepts the language's thousands separator, as in 50,000. */
  typedCount(): number {
    const first = this.peek().at;
    const grouped = new RegExp(`^[1-9]\\d{0,2}(${__lang === 'pt' ? '\\.' : ','}\\d{3})+(?=\\s*;?\\s*$)`).exec(this.sql.slice(first));
    if (!grouped) return this.integer();
    while (this.peek().at < first + grouped[0].length && this.peek().kind !== 'end') this.at++;
    return Number(grouped[0].replace(/\D/g, ''));
  }

  integer(): number {
    const negative = this.accept('-');
    const t = this.peek();
    if (t.kind !== 'number' || !Number.isSafeInteger(t.value)) this.fail();
    this.at++;
    return negative ? -(t.value as number) : (t.value as number);
  }

  end(): void {
    this.accept(';');
    if (this.peek().kind !== 'end') this.fail();
  }

  fail(): never {
    const t = this.peek();
    if (t.kind === 'word' && UNSUPPORTED.has(t.text.toUpperCase())) {
      const word = t.text.toUpperCase();
      throw new SQLError(tr(`the Pocket Database does not support ${word}`, `o Banco de bolso não aceita ${word}`));
    }
    throw new SQLError(t.kind === 'end'
      ? tr('incomplete input', 'o comando termina antes da hora')
      : tr(`near "${t.text}": syntax error`, `perto de "${t.text}": erro de sintaxe`));
  }

  /* ---------- Expressions, from lowest precedence to highest ---------- */

  expr(): Expr {
    let left = this.and();
    while (this.accept('OR')) left = { kind: 'binary', op: 'OR', left, right: this.and() };
    return left;
  }

  private and(): Expr {
    let left = this.not();
    while (this.accept('AND')) left = { kind: 'binary', op: 'AND', left, right: this.not() };
    return left;
  }

  private not(): Expr {
    if (this.accept('NOT')) return { kind: 'not', arg: this.not() };
    return this.comparison();
  }

  private comparison(): Expr {
    let left = this.additive();
    for (;;) {
      if (this.accept('IS')) {
        const not = this.accept('NOT');
        this.expect('NULL');
        left = { kind: 'isnull', arg: left, not };
        continue;
      }
      const op = ['=', '==', '<>', '!=', '<=', '>=', '<', '>'].find(o => this.accept(o));
      if (!op) return left;
      const normal = (op === '==' ? '=' : op === '!=' ? '<>' : op) as BinaryOp;
      left = { kind: 'binary', op: normal, left, right: this.additive() };
    }
  }

  private additive(): Expr {
    let left = this.multiplicative();
    for (;;) {
      const op = this.accept('+') ? '+' : this.accept('-') ? '-' : null;
      if (!op) return left;
      left = { kind: 'binary', op, left, right: this.multiplicative() };
    }
  }

  private multiplicative(): Expr {
    let left = this.unary();
    for (;;) {
      const op = this.accept('*') ? '*' : this.accept('/') ? '/' : null;
      if (!op) return left;
      left = { kind: 'binary', op, left, right: this.unary() };
    }
  }

  private unary(): Expr {
    if (this.accept('-')) {
      const arg = this.unary();
      // A negative number is a literal, as in SQLite: -5 is the value -5, not -(5).
      if (arg.kind === 'literal' && typeof arg.value === 'number') return { kind: 'literal', value: -arg.value };
      return { kind: 'negate', arg };
    }
    if (this.accept('+')) return this.unary();
    return this.primary();
  }

  private primary(): Expr {
    const t = this.peek();
    if (t.kind === 'number' || t.kind === 'string') {
      this.at++;
      return { kind: 'literal', value: t.value as Value };
    }
    if (this.accept('NULL')) return { kind: 'literal', value: null };
    if (this.accept('(')) {
      const inner = this.expr();
      this.expect(')');
      return inner;
    }
    if (t.kind === 'word' && this.is('(', 1)) {
      const fn = t.text.toLowerCase();
      if (fn !== 'count' && fn !== 'sum' && fn !== 'min' && fn !== 'max' && fn !== 'avg') {
        throw new SQLError(tr(`no such function: ${t.text}`, `a função ${t.text} não existe`));
      }
      this.at += 2;
      if (fn === 'count' && this.accept('*')) {
        this.expect(')');
        return { kind: 'aggregate', fn, arg: null };
      }
      const arg = this.expr();
      this.expect(')');
      return { kind: 'aggregate', fn, arg };
    }
    if (t.kind === 'word' && !KEYWORDS.has(t.text.toUpperCase())) {
      this.at++;
      if (this.accept('.')) return { kind: 'column', table: t.text, name: this.name(), index: -1 };
      return { kind: 'column', table: null, name: t.text, index: -1 };
    }
    return this.fail();
  }

  /* The text of an expression as written, which becomes the column name in the result. */
  textSince(start: number): string {
    const first = this.tokens[start];
    const last = this.tokens[this.at - 1];
    return this.sql.slice(first.at, last.end).replace(/\s+/g, ' ');
  }

  get position(): number {
    return this.at;
  }

  /* ---------- Commands ---------- */

  statement(): Statement {
    let s: Statement;
    if (this.accept('CREATE')) {
      if (this.accept('TABLE')) s = this.createTable();
      else {
        this.expect('INDEX');
        const name = this.name();
        this.expect('ON');
        const table = this.name();
        this.expect('(');
        const column = this.name();
        this.expect(')');
        s = { kind: 'create-index', name, table, column };
      }
    } else if (this.accept('ALTER')) {
      s = this.alterTable();
    } else if (this.accept('INSERT')) {
      s = this.insert();
    } else if (this.accept('SELECT')) {
      s = this.select();
    } else if (this.accept('UPDATE')) {
      const table = this.name();
      this.expect('SET');
      const set: { column: string; expr: Expr }[] = [];
      do {
        const column = this.name();
        this.expect('=');
        set.push({ column, expr: this.expr() });
      } while (this.accept(','));
      s = { kind: 'update', table, set, where: this.accept('WHERE') ? this.expr() : null };
    } else if (this.accept('DELETE')) {
      this.expect('FROM');
      const table = this.name();
      s = { kind: 'delete', table, where: this.accept('WHERE') ? this.expr() : null };
    } else if (this.accept('EXPLAIN')) {
      this.expect('QUERY');
      this.expect('PLAN');
      this.expect('SELECT');
      s = { kind: 'explain', select: this.select() };
    } else if (this.accept('BEGIN')) {
      this.accept('TRANSACTION');
      s = { kind: 'begin' };
    } else if (this.accept('COMMIT') || this.accept('END')) {
      this.accept('TRANSACTION');
      s = { kind: 'commit' };
    } else if (this.accept('ROLLBACK')) {
      this.accept('TRANSACTION');
      s = { kind: 'rollback' };
    } else if (this.accept('PRAGMA')) {
      const name = this.name().toLowerCase();
      let value: string | null = null;
      if (this.accept('=')) {
        const t = this.peek();
        if (t.kind !== 'word' && t.kind !== 'number' && t.kind !== 'string') this.fail();
        this.at++;
        value = String(t.kind === 'word' ? t.text : t.value).toLowerCase();
      }
      s = { kind: 'pragma', name, value };
    } else if (this.accept('.')) {
      const command = this.name().toLowerCase();
      if (command !== 'fill') throw new SQLError(tr(`unknown command: .${command}`, `comando desconhecido: .${command}`));
      const table = this.name();
      s = { kind: 'fill', table, count: this.typedCount() };
    } else {
      this.fail();
    }
    this.end();
    return s;
  }

  private createTable(): Statement {
    const name = this.name();
    this.expect('(');
    const columns: Column[] = [];
    do {
      const column = this.name();
      const type = this.typeName();
      let key = false;
      if (this.accept('PRIMARY')) {
        this.expect('KEY');
        if (type.toUpperCase() !== 'INTEGER') throw new SQLError(tr('only an INTEGER column can be the PRIMARY KEY here', 'aqui só uma coluna INTEGER pode ser a PRIMARY KEY'));
        if (columns.some(c => c.key)) throw new SQLError(tr(`table "${name}" has more than one primary key`, `a tabela "${name}" tem mais de uma chave primária`));
        key = true;
      }
      if (columns.some(c => c.name.toLowerCase() === column.toLowerCase())) {
        throw new SQLError(tr(`duplicate column name: ${column}`, `coluna repetida: ${column}`));
      }
      const value = this.accept('DEFAULT') ? this.defaultValue() : undefined;
      columns.push(value === undefined ? { name: column, type, key } : { name: column, type, key, default: value });
    } while (this.accept(','));
    this.expect(')');
    const strict = this.accept('STRICT');
    // In a STRICT table, the type is one of the six SQLite knows, and it cannot be missing.
    if (strict) {
      for (const c of columns) {
        if (c.type === '') throw new SQLError(tr(`missing datatype for ${name}.${c.name}`, `falta o tipo de ${name}.${c.name}`));
        if (!STRICT_TYPES.includes(c.type.toUpperCase())) {
          throw new SQLError(tr(`unknown datatype for ${name}.${c.name}: "${c.type}"`, `tipo desconhecido em ${name}.${c.name}: "${c.type}"`));
        }
      }
    }
    return { kind: 'create-table', name, columns, strict };
  }

  /* A column type as SQLite accepts it: zero or more words, and maybe one or two numbers in
     parentheses. VARCHAR(20) and DOUBLE PRECISION are types; the number changes nothing. */
  private typeName(): string {
    const words: string[] = [];
    while (this.peek().kind === 'word' && !this.is('PRIMARY') && !this.is('DEFAULT')) words.push(this.name());
    if (words.length === 0) return '';
    let size = '';
    if (this.accept('(')) {
      const sizes = [this.signed()];
      if (this.accept(',')) sizes.push(this.signed());
      this.expect(')');
      size = `(${sizes.join(', ')})`;
    }
    return words.join(' ') + size;
  }

  private signed(): string {
    const sign = this.accept('-') ? '-' : (this.accept('+'), '');
    const t = this.peek();
    if (t.kind !== 'number') this.fail();
    this.at++;
    return sign + t.text;
  }

  /* The value of a DEFAULT: a number with or without a sign, a text or NULL. */
  private defaultValue(): Value {
    const sign = this.accept('-') ? -1 : (this.accept('+'), 1);
    const t = this.peek();
    if (t.kind === 'number') {
      this.at++;
      return sign * (t.value as number);
    }
    if (sign === 1 && t.kind === 'string') {
      this.at++;
      return t.value as Value;
    }
    if (sign === 1 && this.accept('NULL')) return null;
    throw new SQLError(tr('Cannot add a column with non-constant default', 'o DEFAULT precisa ser um valor: um número, um texto ou NULL'));
  }

  /* ALTER TABLE: RENAME TO, RENAME COLUMN, ADD COLUMN and DROP COLUMN, with the word COLUMN
     optional as in SQLite. ADD keeps the definition text up to the end of the command: the CREATE
     TABLE parser is what checks the definition, once it is inside it. */
  private alterTable(): Statement {
    this.expect('TABLE');
    const table = this.name();
    if (this.accept('RENAME')) {
      if (this.accept('TO')) return { kind: 'rename-table', table, to: this.name() };
      this.accept('COLUMN');
      const column = this.name();
      this.expect('TO');
      return { kind: 'rename-column', table, column, to: this.name() };
    }
    if (this.accept('DROP')) {
      this.accept('COLUMN');
      return { kind: 'drop-column', table, column: this.name() };
    }
    this.expect('ADD');
    this.accept('COLUMN');
    const first = this.peek();
    if (first.kind === 'end' || first.text === ';') this.fail();
    let last = first;
    while (this.peek().kind !== 'end' && !(this.peek().kind === 'symbol' && this.peek().text === ';')) last = this.tokens[this.at++];
    return { kind: 'add-column', table, definition: this.sql.slice(first.at, last.end) };
  }

  private insert(): Statement {
    this.expect('INTO');
    const table = this.name();
    let columns: string[] | null = null;
    if (this.accept('(')) {
      columns = [];
      do columns.push(this.name()); while (this.accept(','));
      this.expect(')');
    }
    this.expect('VALUES');
    const rows: Expr[][] = [];
    do {
      this.expect('(');
      const row: Expr[] = [];
      do row.push(this.expr()); while (this.accept(','));
      this.expect(')');
      rows.push(row);
    } while (this.accept(','));
    return { kind: 'insert', table, columns, rows };
  }

  select(): SelectStatement {
    if (this.is('DISTINCT')) this.fail();
    let items: { expr: Expr; name: string }[] | null = null;
    if (!this.accept('*')) {
      items = [];
      do {
        const start = this.position;
        const expr = this.expr();
        const text = this.textSince(start);
        const alias = this.alias();
        items.push({ expr, name: alias ?? (expr.kind === 'column' ? expr.name : text) });
      } while (this.accept(','));
    }
    this.expect('FROM');
    const from: { table: string; alias: string }[] = [];
    const on: (Expr | null)[] = [];
    const source = () => {
      const table = this.name();
      from.push({ table, alias: this.alias() ?? table });
    };
    source();
    on.push(null);
    for (;;) {
      if (this.accept(',')) {
        source();
        on.push(null);
      } else if (this.accept('JOIN') || (this.accept('INNER') && (this.expect('JOIN'), true))) {
        source();
        on.push(this.accept('ON') ? this.expr() : null);
      } else {
        break;
      }
    }
    const where = this.accept('WHERE') ? this.expr() : null;
    const groupBy: Expr[] = [];
    if (this.accept('GROUP')) {
      this.expect('BY');
      do groupBy.push(this.expr()); while (this.accept(','));
    }
    const orderBy: OrderTerm[] = [];
    if (this.accept('ORDER')) {
      this.expect('BY');
      do {
        const expr = this.expr();
        const desc = this.accept('DESC');
        if (!desc) this.accept('ASC');
        orderBy.push({ expr, desc });
      } while (this.accept(','));
    }
    const limit = this.accept('LIMIT') ? this.integer() : null;
    return { kind: 'select', items, from, on, where, groupBy, orderBy, limit };
  }
}

/* A command in text becomes a tree. */
function parse(sql: string): Statement {
  return new Parser(sql).statement();
}

/* ---------- Binding names ---------- */

/* The expression with each column replaced by its position in `layout`. */
function bind(expr: Expr, layout: ColumnRef[]): Expr {
  switch (expr.kind) {
    case 'literal':
      return expr;
    case 'column': {
      const name = expr.name.toLowerCase();
      const table = expr.table?.toLowerCase() ?? null;
      const hits: number[] = [];
      layout.forEach((c, i) => {
        if (c.name.toLowerCase() === name && (table === null || c.table.toLowerCase() === table)) hits.push(i);
      });
      const shown = expr.table ? `${expr.table}.${expr.name}` : expr.name;
      if (hits.length === 0) throw new SQLError(tr(`no such column: ${shown}`, `a coluna ${shown} não existe`));
      if (hits.length > 1) throw new SQLError(tr(`ambiguous column name: ${shown}`, `nome de coluna ambíguo: ${shown}`));
      return { kind: 'column', table: layout[hits[0]].table, name: layout[hits[0]].name, index: hits[0] };
    }
    case 'not':
      return { kind: 'not', arg: bind(expr.arg, layout) };
    case 'negate':
      return { kind: 'negate', arg: bind(expr.arg, layout) };
    case 'binary':
      return { kind: 'binary', op: expr.op, left: bind(expr.left, layout), right: bind(expr.right, layout) };
    case 'isnull':
      return { kind: 'isnull', arg: bind(expr.arg, layout), not: expr.not };
    case 'aggregate':
      return { kind: 'aggregate', fn: expr.fn, arg: expr.arg && bind(expr.arg, layout) };
  }
}

/* ---------- Affinity in comparisons ---------- */

/* The affinity of each column of a table, by the rules of checkpoint 17. */
function affinitiesOf(table: TableInfo): Affinity[] {
  return table.columns.map(c => typeAffinity(c.type, table.strict));
}

var COMPARISONS = ['=', '<>', '<', '<=', '>', '>='];

/* A comparison between a column and a value written in the command converts the value by the
   comparison's affinity, as SQLite does before comparing: in an INTEGER column, age = '30' becomes
   age = 30, and in a TEXT column, code = 30 becomes code = '30'. The value is converted here, once,
   before the planner chooses the access; so an index range already comes out in the column's type.
   Between two columns, or between a column and an arithmetic expression, the pocket database does
   not convert (SQLite converts when comparing). `affinities` has the affinity of each column
   position, or null. */
function foldAffinity(expr: Expr, affinities: (Affinity | null)[]): Expr {
  const fold = (e: Expr) => foldAffinity(e, affinities);
  switch (expr.kind) {
    case 'not': return { kind: 'not', arg: fold(expr.arg) };
    case 'negate': return { kind: 'negate', arg: fold(expr.arg) };
    case 'isnull': return { kind: 'isnull', arg: fold(expr.arg), not: expr.not };
    case 'aggregate': return { kind: 'aggregate', fn: expr.fn, arg: expr.arg && fold(expr.arg) };
    case 'binary': {
      const left = fold(expr.left);
      const right = fold(expr.right);
      if (!COMPARISONS.includes(expr.op)) return { kind: 'binary', op: expr.op, left, right };
      const of = (e: Expr) => (e.kind === 'column' ? affinities[e.index] ?? null : null);
      const affinity = compareAffinity(of(left), of(right));
      const convert = (e: Expr): Expr => (affinity && e.kind === 'literal' ? { kind: 'literal', value: applyAffinity(e.value, affinity) } : e);
      return { kind: 'binary', op: expr.op, left: convert(left), right: convert(right) };
    }
    default: return expr;
  }
}

/* A number as text, the SQLite way: an integer as is, and a real with 15 significant digits (or 17,
   when 15 are not enough to get back to the same number), always with a decimal point, and with an
   exponent outside 0.0001 to 10^17: 2.5, 0.1, 1500.0, 1.0e+20, 1.0e-05. */
function numberText(n: number): string {
  if (Number.isSafeInteger(n)) return String(n);
  if (Number.isNaN(n)) return 'NULL';
  if (!Number.isFinite(n)) return n > 0 ? 'Inf' : '-Inf';
  const precision = Number(n.toPrecision(15)) === n ? 15 : 17;
  const [mantissa, exponent] = n.toExponential(precision - 1).split('e');
  const e = Number(exponent);
  const sign = n < 0 ? '-' : '';
  const digits = mantissa.replace(/[-.]/g, '').replace(/0+$/, '') || '0';
  if (e < -4 || e >= 17) return `${sign}${digits[0]}.${digits.slice(1) || '0'}e${e < 0 ? '-' : '+'}${String(Math.abs(e)).padStart(2, '0')}`;
  const whole = e >= 0 ? digits.slice(0, e + 1).padEnd(e + 1, '0') : '0';
  const fraction = e >= 0 ? digits.slice(e + 1) : '0'.repeat(-e - 1) + digits;
  return `${sign}${whole}.${fraction || '0'}`;
}

/* The terms of a WHERE joined by AND, each on its own. */
function conjuncts(expr: Expr | null): Expr[] {
  if (!expr) return [];
  if (expr.kind === 'binary' && expr.op === 'AND') return [...conjuncts(expr.left), ...conjuncts(expr.right)];
  return [expr];
}

/* The column positions an expression uses. */
function columnsUsed(expr: Expr | null, out: Set<number> = new Set()): Set<number> {
  if (!expr) return out;
  switch (expr.kind) {
    case 'column': out.add(expr.index); break;
    case 'not': case 'negate': case 'isnull': columnsUsed(expr.arg, out); break;
    case 'binary': columnsUsed(expr.left, out); columnsUsed(expr.right, out); break;
    case 'aggregate': columnsUsed(expr.arg, out); break;
  }
  return out;
}

function hasAggregate(expr: Expr | null): boolean {
  if (!expr) return false;
  switch (expr.kind) {
    case 'aggregate': return true;
    case 'not': case 'negate': case 'isnull': return hasAggregate(expr.arg);
    case 'binary': return hasAggregate(expr.left) || hasAggregate(expr.right);
    default: return false;
  }
}

function sameExpr(a: Expr, b: Expr): boolean {
  return JSON.stringify(a) === JSON.stringify(b);
}

/* A value as a condition: true, false, or null for unknown. A text is worth the number it starts
   with, as in SQLite. */
function truth(v: Value): boolean | null {
  if (v === null) return null;
  if (typeof v === 'number') return v !== 0;
  return (parseFloat(v) || 0) !== 0;
}

/* ---------- The tree accesses ---------- */

/* A table row: the record's values, with the rowid in place of the INTEGER PRIMARY KEY column
   (which the record stores as NULL). A record written before an ALTER TABLE ADD COLUMN is shorter
   than the table: the missing field takes the column's DEFAULT, or NULL. The DEFAULT is the schema
   text, so it goes through the column's affinity like an inserted value: DEFAULT '7' in an INTEGER
   column reads as 7. */
function tableRow(table: TableInfo, rowid: number, values: Value[]): Row {
  return table.columns.map((c, i) => {
    if (c.key) return rowid;
    if (i < values.length) return values[i];
    return c.default === undefined ? null : applyAffinity(c.default, typeAffinity(c.type, table.strict));
  });
}

function columnsOf(source: Source): ColumnRef[] {
  return source.table.columns.map(c => ({ table: source.alias, name: c.name }));
}

/* Scans the whole table in rowid order. */
class TableScan implements Operator {
  readonly columns: ColumnRef[];
  private cursor: Cursor | null = null;
  private started = false;

  constructor(private readonly pager: Pager, private readonly source: Source) {
    this.columns = columnsOf(source);
  }

  open(): void {
    this.cursor = new Cursor(this.pager, this.source.table.root);
    this.started = false;
  }

  next(): Row | null {
    const c = this.cursor;
    if (!c) return null;
    const ok = this.started ? c.next() : c.first();
    this.started = true;
    return ok ? tableRow(this.source.table, c.rowid(), c.record()) : null;
  }

  close(): void {
    this.cursor = null;
  }
}

function belowHigh(cmp: number, high: Bound | null): boolean {
  return high === null || cmp < 0 || (cmp === 0 && high.inclusive);
}

/* The rows with rowid in the range, starting from a seek. */
class RowidRange implements Operator {
  readonly columns: ColumnRef[];
  private cursor: Cursor | null = null;
  private started = false;

  constructor(private readonly pager: Pager, private readonly source: Source, private readonly low: Bound | null, private readonly high: Bound | null) {
    this.columns = columnsOf(source);
  }

  open(): void {
    this.cursor = new Cursor(this.pager, this.source.table.root);
    this.started = false;
  }

  next(): Row | null {
    const c = this.cursor;
    if (!c) return null;
    let ok: boolean;
    if (this.started) {
      ok = c.next();
    } else {
      this.started = true;
      if (this.low === null) ok = c.first();
      else {
        const v = this.low.value as number;
        c.seek(this.low.inclusive ? Math.ceil(v) : Math.floor(v) + 1);
        ok = c.valid;
      }
    }
    if (!ok) return null;
    const rowid = c.rowid();
    if (!belowHigh(rowid - (this.high?.value as number), this.high)) {
      this.cursor = null;
      return null;
    }
    return tableRow(this.source.table, rowid, c.record());
  }

  close(): void {
    this.cursor = null;
  }
}

/* The rows through the entries of an index in the range. With no bound at all, it goes through
   every entry, NULLs included; with some bound, it skips NULLs, which no comparison accepts, except
   the NULL bound of an IS NULL. When covered, the row comes out with only the index column and the
   rowid, without opening the table. */
class IndexRange implements Operator {
  readonly columns: ColumnRef[];
  private cursor: IndexCursor | null = null;
  private table: Cursor | null = null;
  private started = false;
  private readonly position: number;

  constructor(private readonly pager: Pager, private readonly source: Source, private readonly index: IndexInfo,
              private readonly low: Bound | null, private readonly high: Bound | null, private readonly covering: boolean) {
    this.columns = columnsOf(source);
    this.position = source.table.columns.findIndex(c => c.name.toLowerCase() === index.column.toLowerCase());
  }

  open(): void {
    this.cursor = new IndexCursor(this.pager, this.index.root);
    this.table = this.covering ? null : new Cursor(this.pager, this.source.table.root);
    this.started = false;
  }

  next(): Row | null {
    const c = this.cursor;
    if (!c) return null;
    const bounded = this.low !== null || this.high !== null;
    let ok: boolean;
    if (this.started) ok = c.next();
    else {
      this.started = true;
      ok = this.low === null ? c.first() : (c.seek([this.low.value]), c.valid);
    }
    for (; ok; ok = c.next()) {
      const [value, rowid] = c.key() as [Value, number];
      if (bounded && value === null && this.low?.value !== null) continue;
      if (this.low && !this.low.inclusive && compareValues(value, this.low.value) === 0) continue;
      if (this.high && !belowHigh(compareValues(value, this.high.value), this.high)) break;
      if (this.covering) {
        const row: Row = this.source.table.columns.map(col => (col.key ? rowid : null));
        row[this.position] = value;
        return row;
      }
      this.table!.seek(rowid);
      return tableRow(this.source.table, rowid, this.table!.record());
    }
    this.cursor = null;
    return null;
  }

  close(): void {
    this.cursor = null;
    this.table = null;
  }
}

/* Join by rowid: for each outer row, a seek in the inner table. */
class RowidJoin implements Operator {
  readonly columns: ColumnRef[];
  private cursor: Cursor | null = null;

  constructor(private readonly pager: Pager, private readonly outer: Operator, private readonly source: Source, private readonly outerKey: Expr) {
    this.columns = [...outer.columns, ...columnsOf(source)];
  }

  open(): void {
    this.outer.open();
    this.cursor = new Cursor(this.pager, this.source.table.root);
  }

  next(): Row | null {
    for (let o = this.outer.next(); o; o = this.outer.next()) {
      const key = evaluate(this.outerKey, o);
      if (typeof key !== 'number' || !Number.isSafeInteger(key)) continue;
      if (this.cursor!.seek(key)) return [...o, ...tableRow(this.source.table, key, this.cursor!.record())];
    }
    return null;
  }

  close(): void {
    this.outer.close();
    this.cursor = null;
  }
}

/* Join through an index of the inner table: for each outer row, the entries with the same value. */
class IndexJoin implements Operator {
  readonly columns: ColumnRef[];
  private entries: IndexCursor | null = null;
  private table: Cursor | null = null;
  private current: Row | null = null;
  private key: Value = null;
  private more = false;

  constructor(private readonly pager: Pager, private readonly outer: Operator, private readonly source: Source,
              private readonly index: IndexInfo, private readonly outerKey: Expr) {
    this.columns = [...outer.columns, ...columnsOf(source)];
  }

  open(): void {
    this.outer.open();
    this.entries = new IndexCursor(this.pager, this.index.root);
    this.table = new Cursor(this.pager, this.source.table.root);
    this.current = null;
    this.more = false;
  }

  next(): Row | null {
    const e = this.entries!;
    for (;;) {
      if (this.current && this.more) {
        const [value, rowid] = e.key() as [Value, number];
        if (compareValues(value, this.key) === 0) {
          this.more = e.next();
          this.table!.seek(rowid);
          return [...this.current, ...tableRow(this.source.table, rowid, this.table!.record())];
        }
      }
      this.current = this.outer.next();
      if (!this.current) return null;
      this.key = evaluate(this.outerKey, this.current);
      if (this.key === null) {
        this.more = false;
        continue;
      }
      e.seek([this.key]);
      this.more = e.valid;
    }
  }

  close(): void {
    this.outer.close();
    this.entries = null;
    this.table = null;
  }
}

/* Rows that are already in memory. The tests build operators on top of this: `opens` counts how
   many times someone restarted the read, `pulls` how many rows came out and `closes` how many
   close() calls. */
class Rows implements Operator {
  opens = 0;
  pulls = 0;
  closes = 0;
  private at = -1;

  constructor(readonly columns: ColumnRef[], readonly rows: Row[]) {}

  open(): void {
    this.opens++;
    this.at = 0;
  }

  next(): Row | null {
    if (this.at < 0 || this.at >= this.rows.length) return null;
    this.pulls++;
    return this.rows[this.at++].slice();
  }

  close(): void {
    this.closes++;
    this.at = -1;
  }
}

/* ---------- Building a query ---------- */

interface Built {
  root: Operator;
  columns: string[];
  plan: string[];
  /* The result columns SQLite shows as real: 3 in a REAL column comes out as 3.0. */
  reals: boolean[];
}

function sourcesOf(select: SelectStatement, catalog: Catalog): Source[] {
  const indexes = catalog.indexes();
  const sources = select.from.map(f => {
    const table = catalog.table(f.table);
    return { table, alias: f.alias, indexes: indexes.filter(i => i.table.toLowerCase() === table.name.toLowerCase()) };
  });
  const seen = new Set<string>();
  for (const s of sources) {
    const key = s.alias.toLowerCase();
    if (seen.has(key)) throw new SQLError(tr(`ambiguous table name: ${s.alias}`, `nome de tabela repetido: ${s.alias}`));
    seen.add(key);
  }
  return sources;
}

/* The operator that reads a table the way the planner chose. */
function accessOperator(pager: Pager, source: Source, access: Access): Operator {
  switch (access.kind) {
    case 'rowid': return new RowidRange(pager, source, access.low, access.high);
    case 'index': return new IndexRange(pager, source, access.index!, access.low, access.high, access.covering);
    default: return new TableScan(pager, source);
  }
}

/* In an already bound expression, replaces each part equal to a GROUP BY key or to an aggregate
   with the column in which GroupBy returns that value. */
function overGroups(expr: Expr, keys: Expr[], aggregates: Aggregate[], names: ColumnRef[]): Expr {
  const k = keys.findIndex(key => sameExpr(key, expr));
  if (k >= 0) return { kind: 'column', table: names[k].table, name: names[k].name, index: k };
  switch (expr.kind) {
    case 'aggregate': {
      const a = aggregates.findIndex(g => g.fn === expr.fn && JSON.stringify(g.arg) === JSON.stringify(expr.arg));
      return { kind: 'column', table: '', name: names[keys.length + a].name, index: keys.length + a };
    }
    case 'column':
      throw new SQLError(tr(`${expr.name} must appear in the GROUP BY clause or be used in an aggregate function`,
        `${expr.name} precisa estar no GROUP BY ou dentro de uma agregação`));
    case 'not': return { kind: 'not', arg: overGroups(expr.arg, keys, aggregates, names) };
    case 'negate': return { kind: 'negate', arg: overGroups(expr.arg, keys, aggregates, names) };
    case 'isnull': return { kind: 'isnull', arg: overGroups(expr.arg, keys, aggregates, names), not: expr.not };
    case 'binary':
      return { kind: 'binary', op: expr.op, left: overGroups(expr.left, keys, aggregates, names), right: overGroups(expr.right, keys, aggregates, names) };
    default: return expr;
  }
}

function collectAggregates(expr: Expr, out: Aggregate[]): void {
  switch (expr.kind) {
    case 'aggregate':
      if (!out.some(g => g.fn === expr.fn && JSON.stringify(g.arg) === JSON.stringify(expr.arg))) out.push({ fn: expr.fn, arg: expr.arg });
      return;
    case 'not': case 'negate': case 'isnull': collectAggregates(expr.arg, out); return;
    case 'binary': collectAggregates(expr.left, out); collectAggregates(expr.right, out); return;
  }
}

/* The whole query: the planner chooses how to read each table and how to join, and the operators do
   the rest. The plan comes out as lines, like sqlite3's EXPLAIN QUERY PLAN. */
function buildSelect(select: SelectStatement, catalog: Catalog, pager: Pager): Built {
  const sources = sourcesOf(select, catalog);
  const layout: ColumnRef[] = sources.flatMap(columnsOf);
  const affinities = sources.flatMap(s => affinitiesOf(s.table));
  const bound = (e: Expr) => foldAffinity(bind(e, layout), affinities);
  const items = select.items
    ? select.items.map(item => ({ expr: bound(item.expr), name: item.name }))
    : layout.map((c, i) => ({ expr: { kind: 'column', table: c.table, name: c.name, index: i } as Expr, name: c.name }));
  const where = select.where && bound(select.where);
  if (hasAggregate(where)) throw new SQLError(tr('misuse of aggregate function in WHERE', 'agregação não pode ir no WHERE'));
  const on = select.on.map(e => e && bound(e));
  const groupBy = select.groupBy.map(bound);
  const orderBy = select.orderBy.map(o => ({ expr: foldAffinity(bindOrder(o.expr, layout, items), affinities), desc: o.desc }));
  const reals = items.map(i => isReal(i.expr, affinities));
  const grouped = groupBy.length > 0 || items.some(i => hasAggregate(i.expr)) || orderBy.some(o => hasAggregate(o.expr));

  // What the query reads from the first table: the columns mentioned anywhere, or all of them with *.
  const first = sources[0];
  const width = first.table.columns.length;
  const used = new Set<number>();
  for (const e of [...items.map(i => i.expr), where, ...on, ...groupBy, ...orderBy.map(o => o.expr)]) columnsUsed(e, used);
  const needed = [...used].filter(i => i < width).sort((a, b) => a - b);
  const terms = conjuncts(where).filter(t => [...columnsUsed(t)].every(i => i < width));
  const single = sources.length === 1 && !grouped;
  const access = planAccess(first, terms, needed, single ? orderBy : []);
  const plan = [access.explain];
  let root = accessOperator(pager, first, access);

  let outerWidth = width;
  for (let i = 1; i < sources.length; i++) {
    const inner = sources[i];
    const join = planJoin(inner, on[i], outerWidth);
    plan.push(join.explain);
    const innerKey: Expr | null = join.innerColumn >= 0
      ? { kind: 'column', table: inner.alias, name: inner.table.columns[join.innerColumn].name, index: join.innerColumn }
      : null;
    switch (join.kind) {
      case 'rowid': root = new RowidJoin(pager, root, inner, join.outerKey!); break;
      case 'index': root = new IndexJoin(pager, root, inner, join.index!, join.outerKey!); break;
      case 'hash': root = new HashJoin(root, new TableScan(pager, inner), join.outerKey!, innerKey!); break;
      default: root = new NestedLoopJoin(root, new TableScan(pager, inner), on[i]); break;
    }
    // The equality the join uses is checked again along with the rest of the ON.
    if (join.kind !== 'loop' && on[i]) root = new Filter(root, on[i]!);
    outerWidth += inner.table.columns.length;
  }
  if (where) root = new Filter(root, where);

  let outItems = items;
  let order = orderBy;
  if (grouped) {
    const aggregates: Aggregate[] = [];
    for (const e of [...items.map(i => i.expr), ...orderBy.map(o => o.expr)]) collectAggregates(e, aggregates);
    root = new GroupBy(root, groupBy, aggregates);
    if (groupBy.length > 0) plan.push('USE TEMP B-TREE FOR GROUP BY');
    const names = root.columns;
    outItems = items.map(i => ({ expr: overGroups(i.expr, groupBy, aggregates, names), name: i.name }));
    order = orderBy.map(o => ({ expr: overGroups(o.expr, groupBy, aggregates, names), desc: o.desc }));
  }
  if (order.length > 0 && !(single && access.ordered)) {
    root = new Sort(root, order);
    plan.push('USE TEMP B-TREE FOR ORDER BY');
  }
  root = new Project(root, outItems.map(i => i.expr), outItems.map(i => i.name));
  // A negative limit is no limit, as in SQLite.
  if (select.limit !== null && select.limit >= 0) root = new Limit(root, select.limit);
  return { root, columns: outItems.map(i => i.name), plan, reals };
}

/* The result is real in SQLite: a REAL column (which stores 3 and returns 3.0), avg, and arithmetic
   with a real in it. JavaScript numbers do not tell 3 from 3.0; this is only for display. */
function isReal(expr: Expr, affinities: (Affinity | null)[]): boolean {
  switch (expr.kind) {
    case 'column': return affinities[expr.index] === 'REAL';
    case 'negate': return isReal(expr.arg, affinities);
    case 'aggregate': return expr.fn === 'avg' || (expr.fn !== 'count' && expr.arg !== null && isReal(expr.arg, affinities));
    case 'binary': return ['+', '-', '*', '/'].includes(expr.op) && (isReal(expr.left, affinities) || isReal(expr.right, affinities));
    default: return false;
  }
}

/* An ORDER BY term can be the alias of a result column. */
function bindOrder(expr: Expr, layout: ColumnRef[], items: { expr: Expr; name: string }[]): Expr {
  if (expr.kind === 'column' && expr.table === null) {
    const hit = items.find(i => i.name.toLowerCase() === expr.name.toLowerCase() && !(i.expr.kind === 'column' && i.expr.name.toLowerCase() === expr.name.toLowerCase()));
    if (hit) return hit.expr;
  }
  return bind(expr, layout);
}

/* Runs the query to the end. */
function runSelect(select: SelectStatement, catalog: Catalog, pager: Pager): { columns: string[]; rows: Row[]; plan: string[]; reals: boolean[] } {
  const built = buildSelect(select, catalog, pager);
  const rows: Row[] = [];
  built.root.open();
  try {
    for (let row = built.root.next(); row; row = built.root.next()) rows.push(row);
  } finally {
    built.root.close();
  }
  return { columns: built.columns, rows, plan: built.plan, reals: built.reals };
}
