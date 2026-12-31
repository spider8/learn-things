/* The command layer of the pocket database: takes a command as text, opens the connection's
   transaction, calls the pieces and closes it. Not a learner piece. Every stored value goes through
   checkpoint 17's storeValue: it converts by the column's affinity and, in a STRICT table, rejects
   what SQLite would reject.

   There are two modes, as in SQLite. Without a log (journal_mode=OFF, the default), the flush at
   the end of the command writes the pages straight to the file. With WAL, each commit appends
   frames to the -wal and the database file only changes at a checkpoint; then connections A and B
   each have their own snapshot. */

interface Result {
  columns: string[];
  rows: Value[][];
  /* What changed, for commands that return no rows. */
  message?: string;
  /* How the query was run, one line per table, like sqlite3's EXPLAIN QUERY PLAN. */
  plan?: string[];
  /* The columns SQLite would show as real (3.0), so the console shows them the same way. */
  reals?: boolean[];
}

// "1 row inserted." and "3 rows inserted.", "1 linha inserida." and "3 linhas inseridas.".
function rowsChanged(n: number, en: string, pt: string): string {
  return tr(`${numbered(n, 'en')} ${n === 1 ? 'row' : 'rows'} ${en}.`, `${numbered(n, 'pt')} ${n === 1 ? `linha ${pt}` : `linhas ${pt}s`}.`);
}

/* A count with the language's thousands separator: "1,500" and "1.500". */
function numbered(n: number, lang = __lang): string {
  return String(n).replace(/\B(?=(\d{3})+$)/g, lang === 'pt' ? '.' : ',');
}

/* An error as the screen shows it. The SQL one already comes in its language; that of a piece that
   broke comes from JavaScriptCore or a built-in function, in English, and the app translates it
   through `__words`. */
function errorText(e: any): string {
  if (e instanceof SQLError || e instanceof BusyError) {
    // In SQLite you can drop the index first; here you cannot, and its message does not say that.
    const indexed = /^error in index .+ after drop column|enquanto ele existir$/.test(e.message);
    return indexed ? e.message + tr('; the Pocket Database has no DROP INDEX', '; o Banco de bolso não tem DROP INDEX') : e.message;
  }
  const text = `${e?.name ?? 'Error'}: ${e?.message ?? e}`;
  const words = (globalThis as any).__words;
  return words ? tr(words(text, 'en'), words(text, 'pt')) : text;
}

/* The file as a connection sees it in WAL mode: each page through its snapshot, and what the pager
   writes is held until the commit turns into frames. It looks like Disk, and the pager cannot tell
   the difference. */
class WalView {
  readonly pending = new Map<number, Uint8Array>();
  snapshot: Snapshot = { mark: 0 };

  constructor(readonly disk: Disk, readonly wal: Wal) {}

  pageCount(): number {
    return this.snapshot.mark > 0 ? this.wal.commitSize(this.snapshot.mark) : this.disk.pageCount();
  }

  /* From the log, if a frame up to the snapshot's mark holds the page, or else from the database file. */
  read(n: number): Uint8Array {
    const frame = walFind(this.wal, n, this.snapshot.mark);
    return frame > 0 ? this.wal.frameData(frame) : this.disk.read(n);
  }

  write(n: number, data: Uint8Array): void {
    this.pending.set(n, data.slice());
  }
}

class Connection {
  pager: Pager;
  view: WalView | null = null;
  snapshot: Snapshot | null = null;
  /* Inside a BEGIN … COMMIT. */
  explicit = false;
  /* Holds the right to write in this transaction. */
  writing = false;
  /* The WAL as it was at the last snapshot: if it changed, the pager's cache is stale. */
  stamp = '';

  constructor(readonly name: string, pager: Pager) {
    this.pager = pager;
  }
}

/* A connection's pager. The pages a command touches show up in the lab through trace(), which the
   statement does not ask of the learner: a page their pager hands over without saying anything was
   already in the cache. */
function openPager(disk: Disk, capacity: number): Pager {
  const pager = new Pager(disk, capacity);
  const page = pager.page;
  pager.page = n => {
    const before = __trace.total;
    const found = page.call(pager, n);
    if (__trace.total === before) trace('hit', { page: n });
    return found;
  };
  return pager;
}

/* How many frames the WAL gathers before an automatic checkpoint, like SQLite's default. */
var AUTO_CHECKPOINT = 1000;

class Database {
  readonly disk: Disk;
  wal: Wal | null = null;
  readonly capacity: number;
  private readonly connections = new Map<string, Connection>();

  constructor(disk: Disk = new Disk(), capacity = 16, walFile: WalFile | null = null) {
    this.disk = disk;
    this.capacity = capacity;
    // Header bytes 18 and 19 are 2 in a database in WAL mode: the recovery piece reads the log
    // before anything else.
    if (disk.pageCount() > 0 && disk.peek(1)[18] === 2) this.wal = walOpen(walFile ?? new WalFile());
    this.connection('A');
  }

  get mode(): 'off' | 'wal' {
    return this.wal ? 'wal' : 'off';
  }

  connection(name: string): Connection {
    let c = this.connections.get(name);
    if (!c) {
      if (name !== 'A' && !this.wal) {
        throw new SQLError(tr(`connection ${name} needs WAL mode: run PRAGMA journal_mode = WAL first`,
          `a conexão ${name} precisa do modo WAL: rode PRAGMA journal_mode = WAL antes`));
      }
      c = new Connection(name, openPager(this.disk, this.capacity));
      this.connections.set(name, c);
    }
    return c;
  }

  /* The connection is in the middle of a BEGIN … COMMIT. */
  inTransaction(name: string): boolean {
    return this.connections.get(name)?.explicit ?? false;
  }

  exec(sql: string, name = 'A'): Result {
    const statement = parse(sql);
    const c = this.connection(name);
    switch (statement.kind) {
      case 'begin':
        if (c.explicit) throw new SQLError(tr('cannot start a transaction within a transaction', 'já há uma transação aberta'));
        this.begin(c);
        c.explicit = true;
        return { columns: [], rows: [], message: tr('Transaction started.', 'Transação aberta.') };
      case 'commit':
        if (!c.explicit) throw new SQLError(tr('cannot commit - no transaction is active', 'não há transação aberta para o COMMIT'));
        try {
          this.commit(c);
        } catch (e) {
          this.rollback(c);
          throw e;
        }
        return { columns: [], rows: [], message: tr('Committed.', 'Transação confirmada.') };
      case 'rollback':
        if (!c.explicit) throw new SQLError(tr('cannot rollback - no transaction is active', 'não há transação aberta para o ROLLBACK'));
        this.rollback(c);
        return { columns: [], rows: [], message: tr('Rolled back: nothing from the transaction was written.', 'Desfeita: nada da transação foi gravado.') };
      case 'pragma':
        if (c.explicit) throw new SQLError(tr('cannot change this inside a transaction', 'isso não muda dentro de uma transação'));
        return this.pragma(c, statement.name, statement.value);
    }
    const auto = !c.explicit;
    if (auto) this.begin(c);
    try {
      const result = this.run(c, statement);
      if (auto) this.commit(c);
      return result;
    } catch (thrown) {
      const e = refusal(thrown);
      if (e instanceof SQLError) e.message = localize(e.message);
      // Busy before writing: inside a transaction, it stays open for reading.
      if (e instanceof BusyError && !auto && !c.writing) throw e;
      this.rollback(c);
      if (!auto && e instanceof SQLError) {
        throw new SQLError(e.message + tr('. The whole transaction was rolled back.', '. A transação inteira foi desfeita.'));
      }
      throw e;
    }
  }

  /* Forgets the state of every connection, as if the program reopened the file. This is what the
     lab does after a command interrupted by the deadline. */
  reset(): void {
    for (const c of this.connections.values()) this.rollback(c);
    if (this.wal) {
      this.wal.readers = [];
      this.wal.writer = null;
    }
  }

  /* ---------- Transactions ---------- */

  protected begin(c: Connection): void {
    if (!this.wal) return;
    const snapshot = beginRead(this.wal);
    const stamp = `${this.wal.salt1}:${this.wal.frames}`;
    if (!c.view || c.stamp !== stamp) {
      c.view = new WalView(this.disk, this.wal);
      c.view.snapshot = snapshot;
      c.pager = openPager(c.view as unknown as Disk, this.capacity);
    }
    c.view.snapshot = snapshot;
    c.snapshot = snapshot;
    c.stamp = stamp;
  }

  /* Before the first command that writes in the transaction. */
  protected writeLock(c: Connection): void {
    if (this.wal && !c.writing) {
      beginWrite(this.wal, c.snapshot!);
      c.writing = true;
    }
  }

  protected commit(c: Connection): void {
    c.explicit = false;
    if (!this.wal) {
      const before = this.disk.writes;
      c.pager.flush();
      if (this.disk.writes > before) this.disk.sync();
      return;
    }
    const wal = this.wal;
    if (c.writing) {
      c.pager.flush();
      const pages = [...c.view!.pending.entries()].sort((a, b) => a[0] - b[0]).map(([page, data]) => ({ page, data }));
      c.view!.pending.clear();
      walAppend(wal, pages, c.pager.pageCount);
      endWrite(wal, c.snapshot!);
      c.writing = false;
    }
    endRead(wal, c.snapshot!);
    c.snapshot = null;
    c.stamp = `${wal.salt1}:${wal.frames}`;
    if (wal.frames >= AUTO_CHECKPOINT) walCheckpoint(wal, this.disk, checkpointLimit(wal));
  }

  protected rollback(c: Connection): void {
    c.explicit = false;
    if (this.wal) {
      if (c.writing && c.snapshot) endWrite(this.wal, c.snapshot);
      if (c.snapshot) endRead(this.wal, c.snapshot);
      c.view = null;
      c.stamp = '';
    } else {
      // The pager only writes on flush: what the command changed is in the cache, and the cache goes away.
      c.pager = openPager(this.disk, this.capacity);
    }
    c.writing = false;
    c.snapshot = null;
  }

  /* ---------- Commands ---------- */

  private run(c: Connection, s: Statement): Result {
    const catalog = new Catalog(c.pager);
    switch (s.kind) {
      case 'create-table': {
        // The catalog writes the CREATE TABLE again from the columns, without DEFAULT: here it only
        // comes in through an ALTER TABLE ADD COLUMN, which copies the text as written.
        if (s.columns.some(col => col.default !== undefined)) {
          throw new SQLError(tr('DEFAULT is taken here only by ALTER TABLE … ADD COLUMN', 'aqui o DEFAULT só entra por ALTER TABLE … ADD COLUMN'));
        }
        refuseConstraints(s.columns);
        this.writeLock(c);
        const table = catalog.createTable(s.name, s.columns, s.strict);
        return { columns: [], rows: [], message: tr(`Created table ${table.name} on page ${table.root}.`, `Tabela ${table.name} criada na página ${table.root}.`) };
      }
      case 'create-index': {
        this.writeLock(c);
        const index = catalog.createIndex(s.name, s.table, s.column);
        return { columns: [], rows: [], message: tr(`Created index ${index.name} on page ${index.root}.`, `Índice ${index.name} criado na página ${index.root}.`) };
      }
      case 'insert':
        this.writeLock(c);
        return this.insert(c, catalog, s.table, s.columns, s.rows);
      case 'select': {
        const r = runSelect(s, catalog, c.pager);
        return { columns: r.columns, rows: r.rows, plan: r.plan, reals: r.reals };
      }
      case 'explain': {
        // The plan goes out in the plan field, which the console draws like sqlite3.
        return { columns: [], rows: [], plan: buildSelect(s.select, catalog, c.pager).plan };
      }
      case 'update':
        this.writeLock(c);
        return this.update(c, catalog, s.table, s.set, s.where);
      case 'delete':
        this.writeLock(c);
        return this.delete(c, catalog, s.table, s.where);
      case 'fill':
        this.writeLock(c);
        return this.fill(c, catalog, s.table, s.count);
      case 'rename-table': {
        this.writeLock(c);
        const old = catalog.table(s.table).name;
        renameTable(c.pager, s.table, s.to);
        return { columns: [], rows: [], message: tr(`Table ${old} renamed to ${s.to}: no row was rewritten.`, `Tabela ${old} renomeada para ${s.to}: nenhuma linha foi regravada.`) };
      }
      case 'rename-column': {
        this.writeLock(c);
        renameColumn(c.pager, s.table, s.column, s.to);
        return { columns: [], rows: [], message: tr(`Column ${s.column} renamed to ${s.to}: no row was rewritten.`, `Coluna ${s.column} renomeada para ${s.to}: nenhuma linha foi regravada.`) };
      }
      case 'add-column': {
        const alone = parse(`CREATE TABLE x(${s.definition})`);
        if (alone.kind === 'create-table') refuseConstraints(alone.columns);
        this.writeLock(c);
        addColumn(c.pager, s.table, s.definition);
        return { columns: [], rows: [], message: tr('Column added: no row was rewritten, and the old ones read the default.', 'Coluna acrescentada: nenhuma linha foi regravada, e as antigas leem o valor padrão.') };
      }
      case 'drop-column': {
        this.writeLock(c);
        const n = dropColumn(c.pager, s.table, s.column);
        return { columns: [], rows: [], message: tr(`Column ${s.column} dropped: `, `Coluna ${s.column} removida: `) + rowsChanged(n, 'rewritten', 'regravada') };
      }
      default:
        throw new SQLError(tr('not a statement this database runs', 'não é um comando que este banco roda'));
    }
  }

  private insert(c: Connection, catalog: Catalog, name: string, columns: string[] | null, given: Expr[][]): Result {
    const table = catalog.table(name);
    const order = columns ? columns.map(n => columnIndex(table, n)) : table.columns.map((_, i) => i);
    const rows = given.map(values => {
      if (values.length !== order.length) {
        throw new SQLError(tr(`${values.length} values for ${order.length} columns`, `${values.length} valores para ${order.length} colunas`));
      }
      const row: Value[] = table.columns.map(col => col.default ?? null);
      order.forEach((column, k) => (row[column] = evaluate(values[k], [])));
      return row;
    });
    const indexes = catalog.indexes().filter(i => i.table.toLowerCase() === table.name.toLowerCase());
    for (const row of rows) this.insertOne(c, table, indexes, row);
    return { columns: [], rows: [], message: rowsChanged(rows.length, 'inserted', 'inserida') };
  }

  private insertOne(c: Connection, table: TableInfo, indexes: IndexInfo[], given: Value[], rowid: number | null = null): void {
    const row = given.map((v, i) => storeValue(table, i, v));
    const key = table.columns.findIndex(col => col.key);
    if (key >= 0 && row[key] !== null) rowid = row[key] as number;
    if (rowid === null) {
      const cursor = new Cursor(c.pager, table.root);
      rowid = cursor.last() ? cursor.rowid() + 1 : 1;
    }
    const stored = row.map((v, i) => (i === key ? null : v));
    insertRow(c.pager, table.root, rowid, stored);
    for (const index of indexes) indexInsert(c.pager, index.root, [row[columnIndex(table, index.column)], rowid]);
  }

  /* The rows that pass the WHERE, with the rowid, through the access the planner chooses. In a
     table without INTEGER PRIMARY KEY, a hidden column carries the rowid. */
  private matching(c: Connection, catalog: Catalog, table: TableInfo, where: Expr | null) {
    const hidden = !table.columns.some(col => col.key);
    const withRowid: TableInfo = hidden ? { ...table, columns: [...table.columns, { name: 'rowid', type: 'INTEGER', key: true }] } : table;
    const indexes = catalog.indexes().filter(i => i.table.toLowerCase() === table.name.toLowerCase());
    const source: Source = { table: withRowid, alias: table.name, indexes };
    const layout = columnsOf(source);
    const affinities = affinitiesOf(withRowid);
    const bound = where && foldAffinity(bind(where, layout), affinities);
    // The command changes the row, and does not just read it: as in SQLite, no index is enough on
    // its own. The -1 is a column that none of them has.
    const needed = [...withRowid.columns.map((_, i) => i), -1];
    const access = planAccess(source, conjuncts(bound), needed, []);
    let op = accessOperator(c.pager, source, access);
    if (bound) op = new Filter(op, bound);
    const key = withRowid.columns.findIndex(col => col.key);
    const rows: { rowid: number; values: Value[] }[] = [];
    op.open();
    try {
      for (let row = op.next(); row; row = op.next()) {
        rows.push({ rowid: row[key] as number, values: hidden ? row.slice(0, -1) : row });
      }
    } finally {
      op.close();
    }
    return { rows, plan: [access.explain], layout, affinities, indexes };
  }

  private delete(c: Connection, catalog: Catalog, name: string, where: Expr | null): Result {
    const table = catalog.table(name);
    const { rows, plan, indexes } = this.matching(c, catalog, table, where);
    const stale = new Set<string>();
    for (const row of rows) {
      deleteRow(c.pager, table.root, row.rowid);
      for (const index of indexes) {
        if (stale.has(index.name)) continue;
        if (!this.removeFromIndexLeaf(c, index, [row.values[columnIndex(table, index.column)], row.rowid])) stale.add(index.name);
      }
    }
    for (const index of indexes) if (stale.has(index.name)) this.rebuildIndex(c, table, index);
    return { columns: [], rows: [], plan, message: rowsChanged(rows.length, 'deleted', 'removida') };
  }

  private update(c: Connection, catalog: Catalog, name: string, set: { column: string; expr: Expr }[], where: Expr | null): Result {
    const table = catalog.table(name);
    const { rows, plan, layout, affinities, indexes } = this.matching(c, catalog, table, where);
    const changes = set.map(s => ({ column: columnIndex(table, s.column), expr: foldAffinity(bind(s.expr, layout), affinities) }));
    const key = table.columns.findIndex(col => col.key);
    const stale = new Set<string>();
    // Computes everything first, then changes: a row that changed must not be read again by the WHERE.
    const planned = rows.map(row => {
      const full = key >= 0 ? row.values : [...row.values, row.rowid];
      const next = row.values.slice();
      for (const ch of changes) next[ch.column] = storeValue(table, ch.column, evaluate(ch.expr, full));
      return { row, next };
    });
    for (const { row, next } of planned) {
      deleteRow(c.pager, table.root, row.rowid);
      for (const index of indexes) {
        if (!stale.has(index.name) && !this.removeFromIndexLeaf(c, index, [row.values[columnIndex(table, index.column)], row.rowid])) stale.add(index.name);
      }
    }
    for (const { row, next } of planned) {
      const rowid = key >= 0 ? (next[key] as number) : row.rowid;
      if (key >= 0 && !Number.isSafeInteger(rowid)) throw new SQLError(tr('datatype mismatch', 'tipo de dado incompatível'));
      insertRow(c.pager, table.root, rowid, next.map((v, i) => (i === key ? null : v)));
      for (const index of indexes) if (!stale.has(index.name)) indexInsert(c.pager, index.root, [next[columnIndex(table, index.column)], rowid]);
    }
    for (const index of indexes) if (stale.has(index.name)) this.rebuildIndex(c, table, index);
    return { columns: [], rows: [], plan, message: rowsChanged(rows.length, 'updated', 'alterada') };
  }

  /* Removes the entry from an index leaf when it is not the leaf's last one. False when that is not
     enough. It walks down the pages right here, not with IndexCursor: how the cursor keeps its
     position is up to whoever wrote it, and in the lab that can be the learner's. */
  private removeFromIndexLeaf(c: Connection, index: IndexInfo, key: Value[]): boolean {
    let page = c.pager.page(index.root);
    for (;;) {
      let i = 0;
      while (i < page.cellCount && compareKeys(indexKey(page, i), key) < 0) i++;
      if (i < page.cellCount && compareKeys(indexKey(page, i), key) === 0) {
        if (!page.isLeaf || page.cellCount === 1) return false;
        c.pager.markDirty(page);
        page.removeCell(i);
        return true;
      }
      if (page.isLeaf) return false;
      page = c.pager.page(i < page.cellCount ? getU32(page.cell(i), 0) : page.rightChild);
    }
  }

  /* Removing an entry from an internal index page, or the last one of a leaf, is out of this
     course's scope: in those cases the index is rebuilt from scratch. */
  private rebuildIndex(c: Connection, table: TableInfo, index: IndexInfo): void {
    const pages: number[] = [];
    const walk = (n: number) => {
      const page = c.pager.page(n);
      if (n !== index.root) pages.push(n);
      if (page.isLeaf) return;
      for (let i = 0; i < page.cellCount; i++) walk(getU32(page.cell(i), 0));
      walk(page.rightChild);
    };
    walk(index.root);
    for (const n of pages) c.pager.free(n);
    const root = c.pager.page(index.root);
    root.init(PageKind.INDEX_LEAF);
    c.pager.markDirty(root);
    const position = columnIndex(table, index.column);
    const cursor = new Cursor(c.pager, table.root);
    const keys: Value[][] = [];
    for (let ok = cursor.first(); ok; ok = cursor.next()) keys.push([tableRow(table, cursor.rowid(), cursor.record())[position], cursor.rowid()]);
    for (const key of keys) indexInsert(c.pager, index.root, key);
  }

  /* .fill <tabela> <n>: n sample rows, to watch the tree grow. */
  private fill(c: Connection, catalog: Catalog, name: string, count: number): Result {
    const table = catalog.table(name);
    if (count < 1 || count > 100000) {
      throw new SQLError(tr('.fill takes a number of rows from 1 to 100,000', '.fill recebe um número de linhas de 1 a 100.000'));
    }
    const indexes = catalog.indexes().filter(i => i.table.toLowerCase() === table.name.toLowerCase());
    let seed = getU32(c.pager.page(1).data, Header.CHANGE_COUNTER) * 7919 + 17;
    const random = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
    const words = ['ana', 'bia', 'caio', 'davi', 'eva', 'fábio', 'gil', 'hugo', 'iara', 'joão', 'lia', 'malu'];
    // A value the column stores as is: integer for INTEGER and NUMERIC, real for REAL, text for
    // TEXT and for untyped ones. In a BLOB column of a STRICT table only NULL fits.
    const kinds = table.columns.map(col => (col.key ? 'KEY' : table.strict && col.type.toUpperCase() === 'BLOB' ? 'NULL' : typeAffinity(col.type, table.strict)));
    for (let k = 0; k < count; k++) {
      const row = kinds.map(kind =>
        kind === 'KEY' || kind === 'NULL' ? null
        : kind === 'INTEGER' || kind === 'NUMERIC' ? Math.floor(random() * 10000)
        : kind === 'REAL' ? Math.round(random() * 100000) / 100
        : `${words[Math.floor(random() * words.length)]} ${Math.floor(random() * 1000)}`);
      this.insertOne(c, table, indexes, row);
    }
    return { columns: [], rows: [], message: rowsChanged(count, 'inserted', 'inserida') };
  }

  /* ---------- PRAGMA ---------- */

  protected pragma(c: Connection, name: string, value: string | null): Result {
    const one = (column: string, v: Value): Result => ({ columns: [column], rows: [[v]] });
    switch (name) {
      case 'journal_mode':
        if (value === null || value === this.mode) return one('journal_mode', this.mode);
        if (value === 'wal') return this.toWal(c);
        if (value === 'off' || value === 'delete') return this.toOff(c);
        throw new SQLError(tr(`journal_mode here is OFF or WAL, not ${value.toUpperCase()}`, `journal_mode aqui é OFF ou WAL, e não ${value.toUpperCase()}`));
      case 'wal_checkpoint': {
        if (!this.wal) return { columns: ['busy', 'log', 'checkpointed'], rows: [[0, -1, -1]] };
        const log = this.wal.frames;
        const limit = checkpointLimit(this.wal);
        walCheckpoint(this.wal, this.disk, limit);
        // busy is 0 in PASSIVE mode, the default: a reader in the way only makes the checkpoint stop earlier.
        return { columns: ['busy', 'log', 'checkpointed'], rows: [[0, log, limit]] };
      }
      default:
        throw new SQLError(tr(`unknown pragma: ${name}`, `pragma desconhecido: ${name}`));
    }
  }

  private others(c: Connection): Connection[] {
    return [...this.connections.values()].filter(o => o !== c);
  }

  /* Turns on WAL: header bytes 18 and 19 become 2, written while still without a log. */
  private toWal(c: Connection): Result {
    const page = c.pager.page(1);
    page.data[18] = 2;
    page.data[19] = 2;
    c.pager.markDirty(page);
    c.pager.flush();
    this.disk.sync();
    this.wal = new Wal(new WalFile());
    this.connections.clear();
    this.connection('A');
    return { columns: ['journal_mode'], rows: [['wal']] };
  }

  /* Turns off WAL: writes bytes 18 and 19 back to 1, copies everything to the file and forgets the log. */
  private toOff(c: Connection): Result {
    const wal = this.wal!;
    if (this.others(c).some(o => o.explicit)) {
      throw new SQLError(tr('another connection has a transaction open', 'outra conexão tem uma transação aberta'));
    }
    this.begin(c);
    try {
      this.writeLock(c);
      const page = c.pager.page(1);
      page.data[18] = 1;
      page.data[19] = 1;
      c.pager.markDirty(page);
      this.commit(c);
    } catch (e) {
      this.rollback(c);
      throw e;
    }
    walCheckpoint(wal, this.disk, wal.frames);
    wal.file.truncate(0);
    this.wal = null;
    this.connections.clear();
    this.connection('A');
    return { columns: ['journal_mode'], rows: [['off']] };
  }
}

/* The parser keeps a constraint as more words of the type, so a SQLite file that has them still
   opens. Writing one is another matter: the pocket database would not enforce it, and a UNIQUE
   without the index SQLite expects leaves the file corrupt for SQLite. */
function refuseConstraints(columns: Column[]): void {
  for (const c of columns) {
    const found = /\b(UNIQUE|NOT NULL|COLLATE|REFERENCES|CONSTRAINT)\b/i.exec(c.type);
    if (!found) continue;
    const word = found[1].toUpperCase();
    throw new SQLError(tr(`${word} is not supported here: the pocket database would not enforce it on ${c.name}`,
      `aqui não há ${word}: o banco de bolso não faria a restrição valer em ${c.name}`));
  }
}

/* The pieces' refusals that are the command's error, not the piece's: a duplicate key and a row or
   key that is too large. Their tests ask for Error and RangeError; here they become the SQL error
   the screen shows. */
function refusal(e: unknown): unknown {
  const known = e instanceof Error && /^UNIQUE constraint failed|^insertRow: row too large|^indexInsert: key too large/.test(e.message);
  return known && !(e instanceof SQLError) ? new SQLError((e as Error).message) : e;
}

function columnIndex(table: TableInfo, name: string): number {
  const i = table.columns.findIndex(c => c.name.toLowerCase() === name.toLowerCase());
  if (i < 0) throw new SQLError(tr(`no such column: ${name}`, `a coluna ${name} não existe`));
  return i;
}
