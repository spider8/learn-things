/* O SQL que vem pronto: os tokens, o parser, o encaixe dos nomes nas posições da linha, os acessos
   às árvores e a montagem de uma consulta. Não é peça do aluno; chama as peças da parte 3 (o
   catálogo, os operadores, as junções e o planner) pelo nome, e no Banco de bolso elas podem ser as
   dele. */

var __lang: 'en' | 'pt' = 'en';

/* O que um comando disse, nos dois idiomas, enquanto o laboratório o roda: o histórico fica na tela
   quando o idioma muda. */
var __said: [string, string][] | null = null;

/* `text`, que saiu no idioma de agora, no outro. */
function inOtherLanguage(text: string): string {
  const pt = __lang === 'pt';
  for (const said of __said ?? []) text = text.replace(said[pt ? 1 : 0], () => said[pt ? 0 : 1]);
  return text;
}

function tr(en: string, pt: string): string {
  __said?.push([en, pt]);
  return __lang === 'pt' ? pt : en;
}

// As peças do aluno respondem com as mensagens do SQLite, em inglês; o laboratório as traduz aqui.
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
  /* O tipo como foi declarado ('INTEGER', 'VARCHAR(20)', 'DOUBLE PRECISION'), ou '' sem tipo. */
  type: string;
  /* INTEGER PRIMARY KEY: o próprio rowid, guardado como NULL no registro. */
  key: boolean;
  /* O DEFAULT, quando a coluna tem um. É o valor de uma linha gravada antes de um ALTER TABLE ADD
     COLUMN, que não tem o campo, e de um INSERT que não cita a coluna. */
  default?: Value;
}

interface TableInfo {
  name: string;
  root: number;
  columns: Column[];
  /* Criada com STRICT: cada coluna só aceita valores do tipo dela. */
  strict: boolean;
}

/* A afinidade de uma coluna: o tipo que ela prefere guardar (checkpoint 17). */
type Affinity = 'INTEGER' | 'REAL' | 'NUMERIC' | 'TEXT' | 'BLOB';

interface IndexInfo {
  name: string;
  table: string;
  column: string;
  root: number;
}

type AggregateFn = 'count' | 'sum' | 'min' | 'max' | 'avg';
type BinaryOp = '=' | '<>' | '<' | '<=' | '>' | '>=' | 'AND' | 'OR' | '+' | '-' | '*' | '/';

/* Uma expressão. Depois do encaixe, `index` é a posição da coluna na linha; antes, -1. */
type Expr =
  | { kind: 'literal'; value: Value }
  | { kind: 'column'; table: string | null; name: string; index: number }
  | { kind: 'not'; arg: Expr }
  | { kind: 'negate'; arg: Expr }
  | { kind: 'binary'; op: BinaryOp; left: Expr; right: Expr }
  | { kind: 'isnull'; arg: Expr; not: boolean }
  | { kind: 'aggregate'; fn: AggregateFn; arg: Expr | null };

type Row = Value[];

/* De onde vem cada coluna da linha que um operador devolve. */
interface ColumnRef {
  table: string;
  name: string;
}

/* Um operador: devolve linhas uma de cada vez. open() começa (ou recomeça) do início. */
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

/* Um lado de um intervalo: o valor e se ele próprio entra. */
interface Bound {
  value: Value;
  inclusive: boolean;
}

/* Como o planner decidiu ler uma tabela. */
interface Access {
  kind: 'scan' | 'rowid' | 'index';
  index: IndexInfo | null;
  low: Bound | null;
  high: Bound | null;
  /* O índice tem tudo o que a consulta lê da tabela: a tabela nem é aberta. */
  covering: boolean;
  /* As linhas já saem na ordem do ORDER BY. */
  ordered: boolean;
  explain: string;
}

/* Como o planner decidiu juntar a próxima tabela às linhas que já vieram. */
interface JoinPlan {
  kind: 'rowid' | 'index' | 'hash' | 'loop';
  index: IndexInfo | null;
  /* A expressão do lado de fora (nas posições das linhas de fora) que procura a de dentro. */
  outerKey: Expr | null;
  /* A coluna da tabela de dentro que a igualdade usa, na posição dela na tabela; -1 no laço. */
  innerColumn: number;
  explain: string;
}

/* Uma tabela da consulta: as informações do catálogo, o nome que a consulta usa e os índices dela. */
interface Source {
  table: TableInfo;
  alias: string;
  indexes: IndexInfo[];
}

/* ---------- Comandos ---------- */

interface SelectStatement {
  kind: 'select';
  /* null é o *. */
  items: { expr: Expr; name: string }[] | null;
  from: { table: string; alias: string }[];
  /* on[i] liga from[i] às anteriores; on[0] é sempre null. */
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
  /* A definição da coluna como foi escrita: o SQLite a copia para o CREATE TABLE guardado. */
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

/* Os tipos de uma tabela STRICT. */
var STRICT_TYPES = ['INT', 'INTEGER', 'REAL', 'TEXT', 'BLOB', 'ANY'];

/* Palavras que não podem ser o apelido de uma coluna ou de uma tabela sem AS. */
var KEYWORDS = new Set(['FROM', 'WHERE', 'GROUP', 'ORDER', 'LIMIT', 'JOIN', 'INNER', 'ON', 'AND', 'OR', 'NOT', 'AS', 'BY',
  'ASC', 'DESC', 'IS', 'NULL', 'SET', 'VALUES', 'SELECT', 'INSERT', 'UPDATE', 'DELETE', 'CREATE', 'TABLE', 'INDEX', 'INTO']);

/* SQL que o SQLite aceita e este banco não: o erro diz isso em vez de culpar a sintaxe. */
var UNSUPPORTED = new Set(['DROP', 'VACUUM', 'REPLACE', 'WITH', 'SAVEPOINT', 'RELEASE', 'ATTACH', 'DETACH', 'ANALYZE', 'REINDEX',
  'VIEW', 'TRIGGER', 'UNIQUE', 'TEMP', 'TEMPORARY', 'VIRTUAL', 'IF', 'IMMEDIATE', 'EXCLUSIVE', 'DEFERRED', 'DISTINCT', 'LEFT', 'RIGHT',
  'FULL', 'CROSS', 'NATURAL', 'USING', 'UNION', 'INTERSECT', 'EXCEPT', 'HAVING', 'OFFSET', 'LIKE', 'GLOB', 'IN', 'BETWEEN', 'EXISTS',
  'CASE', 'CAST', 'COLLATE', 'OVER', 'RETURNING']);

/* Destas, as que vêm onde um apelido poderia vir: `a LEFT JOIN b` não é a tabela a com o apelido LEFT. */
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

  /* Um apelido opcional: AS nome, ou um nome que não é palavra-chave. */
  alias(): string | null {
    if (this.accept('AS')) return this.name();
    const t = this.peek();
    const word = t.text.toUpperCase();
    if (t.kind === 'word' && !KEYWORDS.has(word) && !NOT_ALIAS.has(word)) return this.name();
    return null;
  }

  /* A contagem do .fill, que não é SQL: aceita o separador de milhar do idioma, como 50.000. */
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

  /* ---------- Expressões, da menor precedência para a maior ---------- */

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
      // Um número negativo é um literal, como no SQLite: -5 é o valor -5, e não -(5).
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

  /* O texto de uma expressão como foi escrita, que vira o nome da coluna no resultado. */
  textSince(start: number): string {
    const first = this.tokens[start];
    const last = this.tokens[this.at - 1];
    return this.sql.slice(first.at, last.end).replace(/\s+/g, ' ');
  }

  get position(): number {
    return this.at;
  }

  /* ---------- Comandos ---------- */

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
    // Numa tabela STRICT, o tipo é um dos seis que o SQLite conhece, e não pode faltar.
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

  /* O tipo de uma coluna como o SQLite o aceita: zero ou mais palavras, e talvez um ou dois números
     entre parênteses. VARCHAR(20) e DOUBLE PRECISION são tipos; o número não muda nada. */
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

  /* O valor de um DEFAULT: um número com ou sem sinal, um texto ou NULL. */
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

  /* ALTER TABLE: RENAME TO, RENAME COLUMN, ADD COLUMN e DROP COLUMN, com a palavra COLUMN opcional
     como no SQLite. O ADD guarda o texto da definição até o fim do comando: quem confere a
     definição é o parser do CREATE TABLE, quando ela já estiver dentro dele. */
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

/* Um comando de texto vira uma árvore. */
function parse(sql: string): Statement {
  return new Parser(sql).statement();
}

/* ---------- Encaixe dos nomes ---------- */

/* A expressão com cada coluna trocada pela posição dela em `layout`. */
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

/* ---------- Afinidade nas comparações ---------- */

/* A afinidade de cada coluna de uma tabela, pelas regras do checkpoint 17. */
function affinitiesOf(table: TableInfo): Affinity[] {
  return table.columns.map(c => typeAffinity(c.type, table.strict));
}

var COMPARISONS = ['=', '<>', '<', '<=', '>', '>='];

/* Uma comparação entre uma coluna e um valor escrito no comando converte o valor pela afinidade da
   comparação, como o SQLite faz antes de comparar: numa coluna INTEGER, age = '30' vira age = 30, e
   numa coluna TEXT, code = 30 vira code = '30'. O valor é convertido aqui, uma vez, antes de o
   planner escolher o acesso; por isso o intervalo de um índice já sai no tipo da coluna. Entre duas
   colunas, ou entre uma coluna e uma conta, o banco de bolso não converte (o SQLite converte na hora
   de comparar). `affinities` tem a afinidade de cada posição de coluna, ou null. */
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

/* Um número como texto, do jeito do SQLite: o inteiro como está, e o real com 15 algarismos
   significativos (ou 17, quando 15 não bastam para voltar ao mesmo número), sempre com ponto, e
   com expoente fora de 0,0001 a 10^17: 2.5, 0.1, 1500.0, 1.0e+20, 1.0e-05. */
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

/* Os termos de um WHERE ligados por AND, cada um por si. */
function conjuncts(expr: Expr | null): Expr[] {
  if (!expr) return [];
  if (expr.kind === 'binary' && expr.op === 'AND') return [...conjuncts(expr.left), ...conjuncts(expr.right)];
  return [expr];
}

/* As posições de coluna que uma expressão usa. */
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

/* Um valor como condição: true, false, ou null para desconhecido. Um texto vale o número com que
   começa, como no SQLite. */
function truth(v: Value): boolean | null {
  if (v === null) return null;
  if (typeof v === 'number') return v !== 0;
  return (parseFloat(v) || 0) !== 0;
}

/* ---------- Os acessos às árvores ---------- */

/* A linha de uma tabela: os valores do registro, com o rowid no lugar da coluna INTEGER PRIMARY KEY
   (que o registro guarda como NULL). Um registro gravado antes de um ALTER TABLE ADD COLUMN é mais
   curto que a tabela: o campo que falta vale o DEFAULT da coluna, ou NULL. O DEFAULT é o texto do
   esquema, então passa pela afinidade da coluna como um valor inserido: DEFAULT '7' numa coluna
   INTEGER se lê 7. */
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

/* Varre a tabela inteira na ordem do rowid. */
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

/* As linhas com rowid no intervalo, a partir de um seek. */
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

/* As linhas pelas entradas de um índice no intervalo. Sem limite nenhum, passa por todas as
   entradas, NULL inclusive; com algum limite, pula os NULL, que nenhuma comparação aceita, a não ser
   o limite NULL de um IS NULL. Coberto,
   a linha sai só com a coluna do índice e o rowid, sem abrir a tabela. */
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

/* Junção pelo rowid: para cada linha de fora, um seek na tabela de dentro. */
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

/* Junção por um índice da tabela de dentro: para cada linha de fora, as entradas com o mesmo valor. */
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

/* Linhas que já estão na memória. Os testes montam operadores em cima disto: `opens` conta quantas
   vezes alguém recomeçou a leitura, `pulls` quantas linhas saíram e `closes` quantos close(). */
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

/* ---------- Montar uma consulta ---------- */

interface Built {
  root: Operator;
  columns: string[];
  plan: string[];
  /* As colunas do resultado que o SQLite mostra como real: 3 numa coluna REAL sai 3.0. */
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

/* O operador que lê uma tabela do jeito que o planner escolheu. */
function accessOperator(pager: Pager, source: Source, access: Access): Operator {
  switch (access.kind) {
    case 'rowid': return new RowidRange(pager, source, access.low, access.high);
    case 'index': return new IndexRange(pager, source, access.index!, access.low, access.high, access.covering);
    default: return new TableScan(pager, source);
  }
}

/* Troca, numa expressão já encaixada, cada pedaço igual a uma chave do GROUP BY ou a uma agregação
   pela coluna que o GroupBy devolve com aquele valor. */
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

/* A consulta inteira: o planner escolhe como ler cada tabela e como juntar, e os operadores fazem o
   resto. O plano sai em linhas, como o EXPLAIN QUERY PLAN do sqlite3. */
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

  // O que a consulta lê da primeira tabela: as colunas citadas em qualquer lugar, ou todas no *.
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
    // A igualdade usada pela junção é conferida de novo junto com o resto do ON.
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
  // Um limite negativo é nenhum limite, como no SQLite.
  if (select.limit !== null && select.limit >= 0) root = new Limit(root, select.limit);
  return { root, columns: outItems.map(i => i.name), plan, reals };
}

/* O resultado é real no SQLite: uma coluna REAL (que guarda 3 e devolve 3.0), avg, e uma conta
   com um real dentro. Os números do JavaScript não separam 3 de 3.0; isto é só para mostrar. */
function isReal(expr: Expr, affinities: (Affinity | null)[]): boolean {
  switch (expr.kind) {
    case 'column': return affinities[expr.index] === 'REAL';
    case 'negate': return isReal(expr.arg, affinities);
    case 'aggregate': return expr.fn === 'avg' || (expr.fn !== 'count' && expr.arg !== null && isReal(expr.arg, affinities));
    case 'binary': return ['+', '-', '*', '/'].includes(expr.op) && (isReal(expr.left, affinities) || isReal(expr.right, affinities));
    default: return false;
  }
}

/* Um termo do ORDER BY pode ser o apelido de uma coluna do resultado. */
function bindOrder(expr: Expr, layout: ColumnRef[], items: { expr: Expr; name: string }[]): Expr {
  if (expr.kind === 'column' && expr.table === null) {
    const hit = items.find(i => i.name.toLowerCase() === expr.name.toLowerCase() && !(i.expr.kind === 'column' && i.expr.name.toLowerCase() === expr.name.toLowerCase()));
    if (hit) return hit.expr;
  }
  return bind(expr, layout);
}

/* Roda a consulta até o fim. */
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
