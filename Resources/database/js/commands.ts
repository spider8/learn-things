/* A camada de comandos do banco de bolso: recebe um comando de texto, abre a transação da conexão,
   chama as peças e fecha. Não é peça do aluno. Cada valor gravado passa pelo storeValue do
   checkpoint 17: converte pela afinidade da coluna e, numa tabela STRICT, recusa o que o SQLite
   recusaria.

   Há dois modos, como no SQLite. Sem log (journal_mode=OFF, o padrão), o flush do fim do comando
   grava as páginas direto no arquivo. Com WAL, cada commit acrescenta quadros ao -wal e o arquivo
   do banco só muda num checkpoint; aí as conexões A e B têm cada uma o seu snapshot. */

interface Result {
  columns: string[];
  rows: Value[][];
  /* O que mudou, para os comandos que não devolvem linhas. */
  message?: string;
  /* Como a consulta foi feita, uma linha por tabela, como o EXPLAIN QUERY PLAN do sqlite3. */
  plan?: string[];
  /* As colunas que o SQLite mostraria como real (3.0), para o console mostrar igual. */
  reals?: boolean[];
}

// "1 row inserted." e "3 rows inserted.", "1 linha inserida." e "3 linhas inseridas.".
function rowsChanged(n: number, en: string, pt: string): string {
  return tr(`${numbered(n, 'en')} ${n === 1 ? 'row' : 'rows'} ${en}.`, `${numbered(n, 'pt')} ${n === 1 ? `linha ${pt}` : `linhas ${pt}s`}.`);
}

/* Uma contagem com o separador de milhar do idioma: "1,500" e "1.500". */
function numbered(n: number, lang = __lang): string {
  return String(n).replace(/\B(?=(\d{3})+$)/g, lang === 'pt' ? '.' : ',');
}

/* Um erro como a tela o mostra. O do SQL já vem no idioma dela; o de uma peça que quebrou é do
   JavaScriptCore ou de uma função pronta, em inglês, e o app o traduz por `__words`. */
function errorText(e: any): string {
  if (e instanceof SQLError || e instanceof BusyError) {
    // No SQLite dá para tirar o índice antes; aqui não, e a mensagem dele não diz isso.
    const indexed = /^error in index .+ after drop column|enquanto ele existir$/.test(e.message);
    return indexed ? e.message + tr('; the Pocket Database has no DROP INDEX', '; o Banco de bolso não tem DROP INDEX') : e.message;
  }
  const text = `${e?.name ?? 'Error'}: ${e?.message ?? e}`;
  const words = (globalThis as any).__words;
  return words ? tr(words(text, 'en'), words(text, 'pt')) : text;
}

/* O arquivo como uma conexão o vê no modo WAL: cada página pelo snapshot dela, e o que o pager
   grava fica guardado até o commit virar quadros. Tem a mesma cara do Disk, e o pager não sabe a
   diferença. */
class WalView {
  readonly pending = new Map<number, Uint8Array>();
  snapshot: Snapshot = { mark: 0 };

  constructor(readonly disk: Disk, readonly wal: Wal) {}

  pageCount(): number {
    return this.snapshot.mark > 0 ? this.wal.commitSize(this.snapshot.mark) : this.disk.pageCount();
  }

  /* Do log, se um quadro até a marca do snapshot guarda a página, ou então do arquivo do banco. */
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
  /* Dentro de um BEGIN … COMMIT. */
  explicit = false;
  /* Tem o direito de escrever nesta transação. */
  writing = false;
  /* O WAL como estava no último snapshot: se mudou, o cache do pager ficou velho. */
  stamp = '';

  constructor(readonly name: string, pager: Pager) {
    this.pager = pager;
  }
}

/* O pager de uma conexão. As páginas que um comando toca aparecem no laboratório pelo trace(), que o
   enunciado não pede ao aluno: uma página que o pager dele entrega sem dizer nada já estava no cache. */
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

/* Quantos quadros o WAL junta antes de um checkpoint automático, como o padrão do SQLite. */
var AUTO_CHECKPOINT = 1000;

class Database {
  readonly disk: Disk;
  wal: Wal | null = null;
  readonly capacity: number;
  private readonly connections = new Map<string, Connection>();

  constructor(disk: Disk = new Disk(), capacity = 16, walFile: WalFile | null = null) {
    this.disk = disk;
    this.capacity = capacity;
    // Os bytes 18 e 19 do cabeçalho valem 2 num banco em modo WAL: o log é lido pela peça de
    // recuperação antes de qualquer outra coisa.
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

  /* A conexão está no meio de um BEGIN … COMMIT. */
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
      // Ocupado antes de escrever: dentro de uma transação, ela continua aberta para leitura.
      if (e instanceof BusyError && !auto && !c.writing) throw e;
      this.rollback(c);
      if (!auto && e instanceof SQLError) {
        throw new SQLError(e.message + tr('. The whole transaction was rolled back.', '. A transação inteira foi desfeita.'));
      }
      throw e;
    }
  }

  /* Esquece o estado de todas as conexões, como se o programa reabrisse o arquivo. É o que o
     laboratório faz depois de um comando interrompido pelo prazo. */
  reset(): void {
    for (const c of this.connections.values()) this.rollback(c);
    if (this.wal) {
      this.wal.readers = [];
      this.wal.writer = null;
    }
  }

  /* ---------- Transações ---------- */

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

  /* Antes do primeiro comando que escreve na transação. */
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
      // O pager só grava no flush: o que o comando mudou está no cache, e o cache vai embora.
      c.pager = openPager(this.disk, this.capacity);
    }
    c.writing = false;
    c.snapshot = null;
  }

  /* ---------- Comandos ---------- */

  private run(c: Connection, s: Statement): Result {
    const catalog = new Catalog(c.pager);
    switch (s.kind) {
      case 'create-table': {
        // O catálogo escreve o CREATE TABLE de novo a partir das colunas, sem DEFAULT: aqui ele só
        // entra por um ALTER TABLE ADD COLUMN, que copia o texto como foi escrito.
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
        // O plano sai no campo plan, que o console desenha como o sqlite3.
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

  /* As linhas que passam no WHERE, com o rowid, pelo acesso que o planner escolher. Numa tabela sem
     INTEGER PRIMARY KEY, uma coluna escondida leva o rowid. */
  private matching(c: Connection, catalog: Catalog, table: TableInfo, where: Expr | null) {
    const hidden = !table.columns.some(col => col.key);
    const withRowid: TableInfo = hidden ? { ...table, columns: [...table.columns, { name: 'rowid', type: 'INTEGER', key: true }] } : table;
    const indexes = catalog.indexes().filter(i => i.table.toLowerCase() === table.name.toLowerCase());
    const source: Source = { table: withRowid, alias: table.name, indexes };
    const layout = columnsOf(source);
    const affinities = affinitiesOf(withRowid);
    const bound = where && foldAffinity(bind(where, layout), affinities);
    // O comando muda a linha, e não só a lê: como no SQLite, nenhum índice basta sozinho. O -1 é uma
    // coluna que nenhum deles tem.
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
    // Primeiro calcula tudo, depois muda: uma linha que mudou não pode ser lida de novo pelo WHERE.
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

  /* Tira a entrada de uma folha do índice quando ela não é a última da folha. Falso quando isso
     não basta. Desce pelas páginas aqui mesmo, e não com o IndexCursor: como o cursor guarda a
     posição é assunto de quem o escreveu, e no laboratório ele pode ser o do aluno. */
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

  /* Tirar uma entrada de uma página interna do índice, ou a última de uma folha, fica fora deste
     curso: nesses casos o índice é refeito do zero. */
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

  /* .fill <tabela> <n>: n linhas de exemplo, para ver a árvore crescer. */
  private fill(c: Connection, catalog: Catalog, name: string, count: number): Result {
    const table = catalog.table(name);
    if (count < 1 || count > 100000) {
      throw new SQLError(tr('.fill takes a number of rows from 1 to 100,000', '.fill recebe um número de linhas de 1 a 100.000'));
    }
    const indexes = catalog.indexes().filter(i => i.table.toLowerCase() === table.name.toLowerCase());
    let seed = getU32(c.pager.page(1).data, Header.CHANGE_COUNTER) * 7919 + 17;
    const random = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
    const words = ['ana', 'bia', 'caio', 'davi', 'eva', 'fábio', 'gil', 'hugo', 'iara', 'joão', 'lia', 'malu'];
    // Um valor que a coluna guarda como veio: inteiro para INTEGER e NUMERIC, real para REAL, texto
    // para TEXT e para as sem tipo. Numa coluna BLOB de uma tabela STRICT só cabe NULL.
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
        // busy é 0 no modo PASSIVE, o padrão: um leitor no caminho só faz o checkpoint parar antes.
        return { columns: ['busy', 'log', 'checkpointed'], rows: [[0, log, limit]] };
      }
      default:
        throw new SQLError(tr(`unknown pragma: ${name}`, `pragma desconhecido: ${name}`));
    }
  }

  private others(c: Connection): Connection[] {
    return [...this.connections.values()].filter(o => o !== c);
  }

  /* Liga o WAL: os bytes 18 e 19 do cabeçalho passam a 2, gravados ainda sem log. */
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

  /* Desliga o WAL: grava os bytes 18 e 19 de volta a 1, copia tudo para o arquivo e esquece o log. */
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

/* O parser guarda uma restrição como mais palavras do tipo, e assim um arquivo do SQLite que as tem
   continua abrindo. Escrever uma é outra coisa: o banco de bolso não a faria valer, e um UNIQUE sem
   o índice que o SQLite espera deixa o arquivo corrompido para ele. */
function refuseConstraints(columns: Column[]): void {
  for (const c of columns) {
    const found = /\b(UNIQUE|NOT NULL|COLLATE|REFERENCES|CONSTRAINT)\b/i.exec(c.type);
    if (!found) continue;
    const word = found[1].toUpperCase();
    throw new SQLError(tr(`${word} is not supported here: the pocket database would not enforce it on ${c.name}`,
      `aqui não há ${word}: o banco de bolso não faria a restrição valer em ${c.name}`));
  }
}

/* As recusas das peças que são erro do comando, e não da peça: chave repetida e linha ou chave grande
   demais. Os testes delas pedem Error e RangeError; aqui viram o erro de SQL que a tela mostra. */
function refusal(e: unknown): unknown {
  const known = e instanceof Error && /^UNIQUE constraint failed|^insertRow: row too large|^indexInsert: key too large/.test(e.message);
  return known && !(e instanceof SQLError) ? new SQLError((e as Error).message) : e;
}

function columnIndex(table: TableInfo, name: string): number {
  const i = table.columns.findIndex(c => c.name.toLowerCase() === name.toLowerCase());
  if (i < 0) throw new SQLError(tr(`no such column: ${name}`, `a coluna ${name} não existe`));
  return i;
}
