/* O laboratório Banco de bolso: um banco que vive entre um comando e outro, e o que as telas
   precisam saber dele. A tela lê os arquivos, e não a memória das peças: decodifica os bytes com as
   funções de referência, guardadas aqui antes de as peças do aluno entrarem, para mostrar o que
   está gravado de fato. Tudo volta como JSON, que o Swift decodifica.

   Também moram aqui a Queda de energia (__lab.crash*) e os Desafios (__lab.challenge). */

var __lab = (() => {
  const REF: Record<string, any> = __reference;
  const NAMES = Object.keys(REF);
  const ref = { decodeRecord, getVarint, Page, compareValues, walFind, encodeRecord };
  let db = new Database(new Disk(), 16);
  let capacity = 16;

  /* As peças em uso agora, pelo nome: as do aluno, quando ele ligou Minhas peças. */
  function current(): Record<string, any> {
    const out: Record<string, any> = {};
    for (const name of NAMES) out[name] = (0, eval)(name);
    return out;
  }

  /* Troca as peças globais. Um class do topo de um script é uma variável do escopo global, e só
     um eval global alcança a variável pelo nome. */
  function install(pieces: Record<string, any>): void {
    for (const name of NAMES) {
      (globalThis as any).__swap = pieces[name];
      (0, eval)(`${name} = globalThis.__swap`);
    }
  }

  /* Roda com as peças de referência e volta às que estavam. É assim que os desafios montam os dados
     e calculam a resposta certa, mesmo com Minhas peças ligado. */
  function withReference<T>(action: () => T): T {
    const mine = current();
    install(REF);
    try {
      return action();
    } finally {
      install(mine);
    }
  }

  function open(bytes: Uint8Array | null, wal: Uint8Array | null, pages: number, lang: string): void {
    __lang = lang === 'pt' ? 'pt' : 'en';
    capacity = pages;
    db = new Database(bytes && bytes.length > 0 ? Disk.fromBytes(bytes) : new Disk(), capacity, wal && wal.length > 0 ? WalFile.fromBytes(wal) : null);
  }

  /* ---------- O arquivo como está agora ----------
     No modo WAL, a versão mais nova de uma página pode estar num quadro do -wal, e não no arquivo
     do banco. A tela mostra o banco como um leitor que começasse agora o veria. */

  function frameOf(n: number): number {
    return db.wal ? ref.walFind(db.wal, n, db.wal.frames) : 0;
  }

  function peek(n: number): Uint8Array {
    const frame = frameOf(n);
    return frame > 0 ? db.wal!.file.read(Wal.offset(frame) + FRAME_HEADER, PAGE_SIZE) : db.disk.peek(n);
  }

  function pageCount(): number {
    return db.wal && db.wal.frames > 0 ? db.wal.dbSize : db.disk.pageCount();
  }

  /* Um banco qualquer como um leitor o veria agora, só para ler. */
  function viewOf(d: Database): Disk {
    const w = d.wal;
    const frame = (n: number) => (w ? ref.walFind(w, n, w.frames) : 0);
    return {
      pageCount: () => (w && w.frames > 0 ? w.dbSize : d.disk.pageCount()),
      read: (n: number) => (frame(n) > 0 ? w!.file.read(Wal.offset(frame(n)) + FRAME_HEADER, PAGE_SIZE) : d.disk.peek(n).slice()),
      write() {},
    } as unknown as Disk;
  }

  /* Quantas leituras e gravações os dois arquivos já fizeram. O WAL pode trocar no meio de um
     comando (um PRAGMA), e cada objeto guarda as suas contas. */
  function io(wals: Map<Wal, { reads: number; writes: number }>) {
    let reads = db.disk.reads;
    let writes = db.disk.writes;
    if (db.wal && !wals.has(db.wal)) wals.set(db.wal, { reads: 0, writes: 0 });
    for (const [wal, start] of wals) {
      reads += wal.file.reads - start.reads;
      writes += wal.file.writes - start.writes;
    }
    return { reads, writes };
  }

  function exec(sql: string, lang: string, connection = 'A'): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    const wals = new Map<Wal, { reads: number; writes: number }>();
    if (db.wal) wals.set(db.wal, { reads: db.wal.file.reads, writes: db.wal.file.writes });
    const before = io(wals);
    startTrace();
    __said = [];
    let out: Record<string, unknown>;
    try {
      const r = db.exec(sql, connection);
      out = { ok: true, columns: r.columns, rows: r.rows.slice(0, 200), total: r.rows.length, message: r.message ?? null, plan: r.plan ?? null, reals: r.reals ?? null };
    } catch (e: any) {
      const known = e instanceof SQLError || e instanceof BusyError;
      out = { ok: false, error: errorText(e), sqlError: known };
    } finally {
      __trace.on = false;
    }
    out.translated = inOtherLanguage(String(out.message ?? out.error ?? ''));
    __said = null;
    const after = io(wals);
    out.events = __trace.events;
    out.eventsDropped = __trace.total - __trace.events.length;
    out.splits = __trace.splits;
    out.touched = [...__trace.pages];
    out.reads = after.reads - before.reads;
    out.writes = after.writes - before.writes;
    out.connection = connection;
    Object.assign(out, state());
    return JSON.stringify(out);
  }

  /* O modo do banco e quem está no meio de uma transação, para o console. */
  function state() {
    return {
      mode: db.mode,
      openA: db.inTransaction('A'),
      openB: db.inTransaction('B'),
      frames: db.wal ? db.wal.frames : 0,
    };
  }

  /* Depois de um comando interrompido pelo prazo: nenhuma conexão fica com transação aberta. */
  function rollback(): void {
    db.reset();
  }

  /* As tabelas e os índices como um leitor os veria agora, lidos com as peças de referência. */
  function schema(): { type: string; name: string; table: string; root: number; sql: string }[] {
    const out: { type: string; name: string; table: string; root: number; sql: string }[] = [];
    const walk = (n: number, depth: number) => {
      if (depth > 12 || n < 1 || n > pageCount()) return;
      const page = new ref.Page(n, peek(n));
      for (let i = 0; i < page.cellCount; i++) {
        if (page.isLeaf) {
          const [type, name, table, root, sql] = ref.decodeRecord(leafRecord(page.cell(i))) as [string, string, string, number, string];
          out.push({ type, name, table, root, sql });
        } else {
          walk(getU32(page.cell(i), 0), depth + 1);
        }
      }
      if (!page.isLeaf) walk(page.rightChild, depth + 1);
    };
    walk(1, 0);
    return out;
  }

  /* Quantas linhas cada tabela tem no que está confirmado, para comparar com o que o SQLite conta.
     Conta com a referência: é o arquivo que se confere, e não as peças. */
  function counts(): string {
    const out: Record<string, number> = {};
    withReference(() => {
      const pager = new Pager(viewOf(db), 64);
      for (const entry of schema()) {
        if (entry.type !== 'table') continue;
        try {
          const cursor = new Cursor(pager, entry.root);
          let n = 0;
          for (let ok = cursor.first(); ok; ok = cursor.next()) n++;
          out[entry.name] = n;
        } catch {
          out[entry.name] = -1;
        }
      }
    });
    return JSON.stringify(out);
  }

  /* Que árvore usa cada página: a raiz de cada tabela e índice, descendo pelos filhos. */
  function owners(): Map<number, string> {
    const map = new Map<number, string>([[1, 'sqlite_schema']]);
    const walk = (n: number, name: string, depth: number) => {
      if (depth > 12 || n < 1 || n > pageCount()) return;
      map.set(n, name);
      const page = new ref.Page(n, peek(n));
      if (page.isLeaf) return;
      for (let i = 0; i < page.cellCount; i++) walk(getU32(page.cell(i), 0), name, depth + 1);
      walk(page.rightChild, name, depth + 1);
    };
    walk(1, 'sqlite_schema', 0);
    for (const entry of schema()) walk(entry.root, entry.name, 0);
    return map;
  }

  function freePages(): Set<number> {
    const free = new Set<number>();
    let trunk = getU32(peek(1), Header.FIRST_FREELIST_TRUNK);
    while (trunk !== 0 && !free.has(trunk) && trunk <= pageCount()) {
      free.add(trunk);
      const data = peek(trunk);
      const leaves = Math.min(getU32(data, 4), PAGE_SIZE / 4 - 2);
      for (let i = 0; i < leaves; i++) free.add(getU32(data, 8 + 4 * i));
      trunk = getU32(data, 0);
    }
    return free;
  }

  function overview(): string {
    const first = peek(1);
    const own = owners();
    const free = freePages();
    const pages = [];
    for (let n = 1; n <= pageCount(); n++) {
      const inWal = frameOf(n) > 0;
      if (free.has(n)) {
        pages.push({ n, kind: 0, owner: null, cells: 0, used: 0, free: PAGE_SIZE, inWal });
        continue;
      }
      const page = new ref.Page(n, peek(n));
      const kind = page.kind;
      const known = kind === 2 || kind === 5 || kind === 10 || kind === 13;
      const room = known ? page.freeSpace() : 0;
      pages.push({ n, kind: known ? kind : -1, owner: own.get(n) ?? null, cells: known ? page.cellCount : 0, used: PAGE_SIZE - room, free: room, inWal });
    }
    return JSON.stringify({
      pageCount: pageCount(),
      changeCounter: getU32(first, Header.CHANGE_COUNTER),
      schemaCookie: getU32(first, Header.SCHEMA_COOKIE),
      freeCount: getU32(first, Header.FREELIST_COUNT),
      schema: schema(),
      pages,
      ...state(),
    });
  }

  function short(v: Value): string {
    if (v === null) return 'NULL';
    if (typeof v === 'string') return JSON.stringify(v.length > 24 ? v.slice(0, 24) + '…' : v);
    return String(v);
  }

  /* Uma página por dentro: as áreas, as células decodificadas e os bytes. */
  function page(n: number): string {
    if (n < 1 || n > pageCount()) return JSON.stringify(null);
    const data = peek(n);
    const frame = frameOf(n);
    const hex = Array.from(data, b => b.toString(16).padStart(2, '0')).join('');
    if (freePages().has(n)) {
      return JSON.stringify({ n, kind: 0, trunk: isTrunk(n), hex, start: 0, headerSize: 0, cellCount: 0, contentStart: PAGE_SIZE, free: PAGE_SIZE, rightChild: null, cells: [], frame });
    }
    const p = new ref.Page(n, data);
    const known = p.kind === 2 || p.kind === 5 || p.kind === 10 || p.kind === 13;
    if (!known) return JSON.stringify({ n, kind: -1, hex, start: p.start, headerSize: 0, cellCount: 0, contentStart: PAGE_SIZE, free: 0, rightChild: null, cells: [], frame });
    const cells = [];
    for (let i = 0; i < p.cellCount; i++) {
      const offset = getU16(data, p.start + p.headerSize + 2 * i);
      const cell = p.cell(i);
      let text = '';
      let child: number | null = null;
      try {
        switch (p.kind) {
          case 13: text = `${leafRowid(cell)}: ${ref.decodeRecord(leafRecord(cell)).map(short).join(', ')}`; break;
          case 5: child = getU32(cell, 0); text = `≤ ${ref.getVarint(cell, 4).value}`; break;
          case 10: text = ref.decodeRecord(indexRecord(p, cell)).map(short).join(', '); break;
          case 2: child = getU32(cell, 0); text = ref.decodeRecord(indexRecord(p, cell)).map(short).join(', '); break;
        }
      } catch (e: any) {
        text = `⚠ ${errorText(e).replace(/^\w*Error: /, '')}`;
      }
      cells.push({ i, offset, size: cell.length, child, text });
    }
    return JSON.stringify({
      n, kind: p.kind, hex, start: p.start, headerSize: p.headerSize, cellCount: p.cellCount,
      contentStart: getU16(data, p.start + 5), free: p.freeSpace(), rightChild: p.isLeaf ? null : p.rightChild, cells, frame,
    });
  }

  function isTrunk(n: number): boolean {
    let trunk = getU32(peek(1), Header.FIRST_FREELIST_TRUNK);
    const seen = new Set<number>();
    while (trunk !== 0 && !seen.has(trunk)) {
      if (trunk === n) return true;
      seen.add(trunk);
      trunk = getU32(peek(trunk), 0);
    }
    return false;
  }

  /* A árvore a partir de uma raiz, para desenhar: cada nó com as chaves que cabem num rótulo. */
  function tree(root: number): string {
    const node = (n: number, depth: number): unknown => {
      const p = new ref.Page(n, peek(n));
      const keys: string[] = [];
      const count = p.cellCount;
      const pick = count <= 6 ? [...Array(count).keys()] : [0, 1, 2, count - 3, count - 2, count - 1];
      for (const i of pick) {
        const cell = p.cell(i);
        try {
          switch (p.kind) {
            case 13: keys.push(String(leafRowid(cell))); break;
            case 5: keys.push(String(ref.getVarint(cell, 4).value)); break;
            default: keys.push(short(ref.decodeRecord(indexRecord(p, cell))[0])); break;
          }
        } catch {
          keys.push('⚠');
        }
      }
      const children: unknown[] = [];
      if (!p.isLeaf && depth < 8) {
        for (let i = 0; i < count; i++) children.push(node(getU32(p.cell(i), 0), depth + 1));
        children.push(node(p.rightChild, depth + 1));
      }
      return { page: n, kind: p.kind, cells: count, used: PAGE_SIZE - p.freeSpace(), keys, elided: count > 6, children };
    };
    return JSON.stringify(node(root, 0));
  }

  /* ---------- O WAL ----------
     O arquivo -wal quadro a quadro, lido dos bytes: o que o cabeçalho diz, cada quadro com a página
     e o commit, e onde estão os leitores e o checkpoint. */
  function wal(): string {
    if (!db.wal) return JSON.stringify({ mode: db.mode, frames: [], size: 0 });
    const w = db.wal;
    const file = w.file;
    const header = file.read(0, WAL_HEADER);
    const salt1 = getU32(header, 16);
    const salt2 = getU32(header, 20);
    const frames = [];
    const latest = new Map<number, number>();
    for (let k = 1; k <= w.frames; k++) latest.set(getU32(file.read(Wal.offset(k), 4), 0), k);
    for (let k = 1; Wal.offset(k) + FRAME_SIZE <= file.size && frames.length < 500; k++) {
      const head = file.read(Wal.offset(k), FRAME_HEADER);
      const page = getU32(head, 0);
      const current = getU32(head, 8) === salt1 && getU32(head, 12) === salt2;
      frames.push({
        k, page, commit: getU32(head, 4),
        sum1: getU32(head, 16), sum2: getU32(head, 20),
        // Um quadro de antes do último recomeço tem os sais velhos: não vale mais.
        current: current && k <= w.frames,
        latest: latest.get(page) === k,
        copied: k <= w.backfilled,
      });
    }
    return JSON.stringify({
      mode: db.mode, size: file.size,
      magic: getU32(header, 0), checkpointSeq: getU32(header, 12), salt1, salt2,
      committed: w.frames, backfilled: w.backfilled, dbSize: w.dbSize,
      readers: w.readers.map(r => r.mark), writer: w.writer ? w.writer.mark : null,
      frames,
    });
  }

  function bytes(): Uint8Array {
    return db.disk.bytes();
  }

  function walBytes(): Uint8Array | null {
    return db.wal && db.wal.file.size > 0 ? db.wal.file.bytes() : null;
  }

  /* ---------- Queda de energia ----------
     Um roteiro roda com o disco anotando cada operação. Depois, para um ponto de corte, os dois
     arquivos são refeitos a partir do começo e das operações até ali, e o banco reabre com as peças
     em uso. O modelo do disco: uma gravação fica num cache até o sync do arquivo; a energia acaba
     e o cache pode chegar inteiro ao disco, não chegar, ou chegar com a última gravação pela
     metade. */

  interface Scenario {
    setup: string[];
    script: string[];
    check: string;
  }

  const pad = (n: number) => 'x'.repeat(n);
  const SCENARIOS: Record<string, Scenario> = {
    // Três transferências entre contas em folhas diferentes: o dinheiro não pode sumir nem dobrar.
    transfer: {
      setup: [
        'CREATE TABLE account (id INTEGER PRIMARY KEY, owner TEXT, balance INTEGER)',
        ...Array.from({ length: 60 }, (_, i) => `INSERT INTO account VALUES (${i + 1}, 'owner ${i + 1} ${pad(110)}', 100)`),
      ],
      script: [
        'BEGIN', 'UPDATE account SET balance = balance - 30 WHERE id = 2', 'UPDATE account SET balance = balance + 30 WHERE id = 59', 'COMMIT',
        'BEGIN', 'UPDATE account SET balance = balance - 45 WHERE id = 31', 'UPDATE account SET balance = balance + 45 WHERE id = 3', 'COMMIT',
        'BEGIN', 'UPDATE account SET balance = balance - 5 WHERE id = 60', 'UPDATE account SET balance = balance + 5 WHERE id = 1', 'COMMIT',
      ],
      check: 'SELECT id, balance FROM account ORDER BY id',
    },
    // Cinquenta inserções numa tabela com índice: as páginas se dividem, nas duas árvores.
    inserts: {
      setup: ['CREATE TABLE note (id INTEGER PRIMARY KEY, body TEXT)', 'CREATE INDEX note_body ON note(body)'],
      script: Array.from({ length: 50 }, (_, i) => `INSERT INTO note VALUES (${i + 1}, 'note ${(i * 37) % 50} ${pad(300)}')`),
      check: 'SELECT id, body FROM note ORDER BY id',
    },
    // Transferências, um checkpoint no meio e mais uma: o checkpoint grava no arquivo do banco.
    checkpoint: {
      setup: [
        'CREATE TABLE account (id INTEGER PRIMARY KEY, owner TEXT, balance INTEGER)',
        ...Array.from({ length: 60 }, (_, i) => `INSERT INTO account VALUES (${i + 1}, 'owner ${i + 1} ${pad(110)}', 100)`),
      ],
      script: [
        'BEGIN', 'UPDATE account SET balance = balance - 30 WHERE id = 2', 'UPDATE account SET balance = balance + 30 WHERE id = 59', 'COMMIT',
        "INSERT INTO account VALUES (61, 'new', 0)",
        'PRAGMA wal_checkpoint',
        'BEGIN', 'UPDATE account SET balance = balance - 45 WHERE id = 31', 'UPDATE account SET balance = balance + 45 WHERE id = 61', 'COMMIT',
      ],
      check: 'SELECT id, balance FROM account ORDER BY id',
    },
  };

  interface Recording {
    scenario: string;
    mode: 'off' | 'wal';
    baseDB: Uint8Array;
    baseWAL: Uint8Array;
    ops: FileOp[];
    /* Para cada operação, o comando do roteiro que a fez. */
    statementOf: number[];
    /* Depois de quantas operações cada transação foi confirmada, e o estado depois dela. */
    commits: { after: number; statement: number }[];
    states: string[];
    error: string | null;
  }

  let recording: Recording | null = null;
  let lastCut: { db: Uint8Array; wal: Uint8Array } | null = null;

  function stateOf(d: Database, sql: string): string {
    return JSON.stringify(d.exec(sql).rows);
  }

  function record(name: string, mode: 'off' | 'wal'): Recording {
    const scenario = SCENARIOS[name];
    // O ponto de partida e os estados esperados vêm da referência; só o roteiro gravado usa as
    // peças em uso.
    const { baseDB, baseWAL, states } = withReference(() => {
      __salt.seed = 0x5eed1e55;
      const setup = new Database(new Disk(), capacity);
      for (const sql of scenario.setup) setup.exec(sql);
      if (mode === 'wal') setup.exec('PRAGMA journal_mode = WAL');
      const baseDB = setup.disk.bytes();
      const baseWAL = setup.wal ? setup.wal.file.bytes() : new Uint8Array(0);
      const states = [stateOf(setup, scenario.check)];
      for (const sql of scenario.script) {
        setup.exec(sql);
        if (!setup.inTransaction('A')) states.push(stateOf(setup, scenario.check));
      }
      return { baseDB, baseWAL, states };
    });

    __salt.seed = 0x5eed1e55;
    const run = new Database(Disk.fromBytes(baseDB), capacity, mode === 'wal' ? WalFile.fromBytes(baseWAL) : null);
    const rec: Recording = { scenario: name, mode, baseDB, baseWAL, ops: [], statementOf: [], commits: [], states, error: null };
    __ops.list = [];
    __ops.on = true;
    try {
      scenario.script.forEach((sql, i) => {
        const start = __ops.list.length;
        run.exec(sql);
        for (let k = start; k < __ops.list.length; k++) rec.statementOf.push(i);
        if (!run.inTransaction('A')) rec.commits.push({ after: __ops.list.length, statement: i });
      });
    } catch (e: any) {
      rec.error = errorText(e);
    } finally {
      __ops.on = false;
      rec.ops = __ops.list;
      __ops.list = [];
    }
    return rec;
  }

  function crashRecord(name: string, mode: string, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    recording = record(name, mode === 'wal' ? 'wal' : 'off');
    const r = recording;
    return JSON.stringify({
      scenario: r.scenario, mode: r.mode, error: r.error,
      script: SCENARIOS[r.scenario].script,
      commits: r.commits,
      ops: r.ops.map((op, i) => ({
        i, file: op.file, kind: op.kind, statement: r.statementOf[i] ?? -1,
        page: op.file === 'db' ? op.page ?? null : null,
        frame: op.file === 'wal' && op.kind === 'write' && (op.offset ?? 0) >= WAL_HEADER ? ((op.offset! - WAL_HEADER) / FRAME_SIZE | 0) + 1 : null,
        header: op.file === 'wal' && op.kind === 'write' && op.offset === 0,
        walPage: op.file === 'wal' && op.kind === 'write' && (op.offset ?? 0) >= WAL_HEADER ? getU32(op.data!, 0) : null,
      })),
    });
  }

  /* Os dois arquivos como ficaram no disco quando a energia acabou depois de `point` operações. */
  function filesAt(r: Recording, point: number, lose: boolean, torn: boolean): { db: Uint8Array; wal: Uint8Array } {
    const files = {
      db: { durable: r.baseDB.slice(), pending: [] as FileOp[] },
      wal: { durable: r.baseWAL.slice(), pending: [] as FileOp[] },
    };
    const apply = (bytes: Uint8Array, op: FileOp, half: boolean): Uint8Array => {
      if (op.kind === 'truncate') return bytes.slice(0, Math.min(op.size!, bytes.length));
      const at = op.file === 'db' ? (op.page! - 1) * PAGE_SIZE : op.offset!;
      const data = half ? op.data!.subarray(0, op.data!.length >> 1) : op.data!;
      const out = at + data.length > bytes.length ? new Uint8Array(at + data.length) : bytes;
      if (out !== bytes) out.set(bytes);
      out.set(data, at);
      return out;
    };
    for (let i = 0; i < point; i++) {
      const op = r.ops[i];
      const f = files[op.file];
      if (op.kind === 'sync') {
        for (const p of f.pending) f.durable = apply(f.durable, p, false);
        f.pending = [];
      } else {
        f.pending.push(op);
      }
    }
    // A última gravação antes do corte, se ainda estava no cache.
    let last: FileOp | null = null;
    for (let i = point - 1; i >= 0; i--) {
      if (r.ops[i].kind === 'write') {
        last = files[r.ops[i].file].pending.includes(r.ops[i]) ? r.ops[i] : null;
        break;
      }
    }
    const out: { db: Uint8Array; wal: Uint8Array } = { db: files.db.durable, wal: files.wal.durable };
    for (const name of ['db', 'wal'] as const) {
      for (const op of files[name].pending) {
        if (op === last && torn) out[name] = apply(out[name], op, true);
        else if (!lose) out[name] = apply(out[name], op, false);
      }
    }
    // O arquivo do banco cresce de página em página: uma página pela metade no fim completa a página.
    if (out.db.length % PAGE_SIZE !== 0) {
      const whole = new Uint8Array(Math.ceil(out.db.length / PAGE_SIZE) * PAGE_SIZE);
      whole.set(out.db);
      out.db = whole;
    }
    return out;
  }

  /* Reabre os arquivos com as peças em uso e diz se o banco sobreviveu: abre, as árvores estão
     inteiras, o índice tem uma entrada por linha, e o estado é o da última transação confirmada ou
     o da que estava a caminho. */
  function judge(r: Recording, files: { db: Uint8Array; wal: Uint8Array }, point: number) {
    const confirmed = r.commits.filter(c => c.after <= point).length;
    const allowed = [r.states[confirmed], r.states[confirmed + 1]].filter(s => s !== undefined);
    let state: string | null = null;
    let problem: string | null = null;
    try {
      const reopened = new Database(Disk.fromBytes(files.db), capacity, WalFile.fromBytes(files.wal));
      state = stateOf(reopened, SCENARIOS[r.scenario].check);
      problem = structure(reopened);
      if (!problem && !allowed.includes(state)) {
        problem = tr('The data matches no transaction: something is half done.', 'Os dados não batem com nenhuma transação: algo ficou pela metade.');
      }
    } catch (e: any) {
      problem = tr(`Reading the file back stopped with an error, so the database cannot be used: ${errorText(e)}.`,
        `A leitura do arquivo parou com um erro, e o banco não pode ser usado: ${errorText(e)}.`);
    }
    const outcome = problem ? 'broken' : state === r.states[confirmed] ? 'confirmed' : 'inFlight';
    return { survived: problem === null, outcome, problem, confirmed, state, expected: r.states[confirmed], inFlight: r.states[confirmed + 1] ?? null };
  }

  /* As árvores do arquivo reaberto, lidas com a referência: cada tabela e cada índice percorridos
     sem erro, chaves em ordem, e tantas entradas no índice quantas linhas na tabela. */
  function structure(d: Database): string | null {
    return withReference(() => {
      const pager = new Pager(viewOf(d), 64);
      const catalog = new Catalog(pager);
      const rows = new Map<string, number>();
      for (const table of catalog.tables()) {
        const cursor = new Cursor(pager, table.root);
        let n = 0;
        let previous = -Infinity;
        for (let ok = cursor.first(); ok; ok = cursor.next()) {
          if (cursor.rowid() <= previous) return tr(`Table ${table.name}: rowids out of order.`, `Tabela ${table.name}: rowids fora de ordem.`);
          previous = cursor.rowid();
          cursor.record();
          if (++n > 1e6) break;
        }
        rows.set(table.name.toLowerCase(), n);
      }
      for (const index of catalog.indexes()) {
        const cursor = new IndexCursor(pager, index.root);
        let n = 0;
        let previous: Value[] | null = null;
        for (let ok = cursor.first(); ok; ok = cursor.next()) {
          const key = cursor.key();
          if (previous && compareKeys(previous, key) >= 0) return tr(`Index ${index.name}: keys out of order.`, `Índice ${index.name}: chaves fora de ordem.`);
          previous = key;
          if (++n > 1e6) break;
        }
        if (n !== rows.get(index.table.toLowerCase())) {
          const total = rows.get(index.table.toLowerCase()) ?? 0;
          return tr(`Index ${index.name} has ${numbered(n)} ${n === 1 ? 'entry' : 'entries'} for ${numbered(total)} ${total === 1 ? 'row' : 'rows'}.`,
            `O índice ${index.name} tem ${numbered(n)} ${n === 1 ? 'entrada' : 'entradas'} para ${numbered(total)} ${total === 1 ? 'linha' : 'linhas'}.`);
        }
      }
      return null;
    });
  }

  /* Um ponto de corte: os arquivos ficam guardados para o Swift conferir com o sqlite3. */
  function crashCut(point: number, lose: boolean, torn: boolean, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    if (!recording) return JSON.stringify(null);
    const files = filesAt(recording, Math.max(0, Math.min(point, recording.ops.length)), lose, torn);
    lastCut = files;
    return JSON.stringify(judge(recording, files, point));
  }

  /* Um ponto de corte com cada escolha do disco: quantos sobrevivem, e o primeiro que não. O Swift
     pede um ponto de cada vez, para a tela mostrar quantos já foram. */
  function crashAll(point: number, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    if (!recording) return JSON.stringify(null);
    const r = recording;
    let total = 0;
    let survived = 0;
    let firstFailure: { point: number; lose: boolean; torn: boolean; problem: string | null } | null = null;
    for (const [lose, torn] of [[false, false], [true, false], [false, true]]) {
      const verdict = judge(r, filesAt(r, point, lose, torn), point);
      total++;
      if (verdict.survived) survived++;
      else if (!firstFailure) firstFailure = { point, lose, torn, problem: verdict.problem };
    }
    return JSON.stringify({ points: r.ops.length + 1, total, survived, firstFailure });
  }

  function crashBytes(): Uint8Array | null {
    return lastCut ? lastCut.db : null;
  }

  function crashWAL(): Uint8Array | null {
    return lastCut && lastCut.wal.length > 0 ? lastCut.wal : null;
  }

  /* ---------- Desafios ----------
     Cada desafio monta os dados com a referência, abre o banco com o cache vazio e conta as
     páginas que a consulta lê com as peças em uso. A resposta certa vem da referência. */

  /* Uma tabela inteira de uma vez, folha por folha e depois os níveis de cima, como o SQLite faz
     num CREATE INDEX: inserir 100 mil linhas uma a uma, olhando célula por célula, levaria minutos. */
  function bulkTable(pager: Pager, root: number, rows: { rowid: number; values: Value[] }[]): void {
    let level: { page: number; key: number }[] = [];
    let leaf: Page | null = null;
    let last = 0;
    const close = () => {
      if (leaf) level.push({ page: leaf.number, key: last });
    };
    for (const row of rows) {
      const cell = leafCell(row.rowid, ref.encodeRecord(row.values));
      if (!leaf || !leaf.insertCell(leaf.cellCount, cell)) {
        close();
        leaf = pager.allocate();
        leaf.init(PageKind.TABLE_LEAF);
        leaf.insertCell(0, cell);
      }
      last = row.rowid;
    }
    close();
    while (level.length > 1) {
      const up: { page: number; key: number }[] = [];
      let page: Page | null = null;
      for (let i = 0; i < level.length; i++) {
        const child = level[i];
        if (!page) {
          page = pager.allocate();
          page.init(PageKind.TABLE_INTERIOR);
        }
        const isLast = i === level.length - 1;
        if (isLast || !page.insertCell(page.cellCount, interiorCell(child.page, child.key))) {
          page.rightChild = child.page;
          up.push({ page: page.number, key: child.key });
          page = null;
        }
      }
      level = up;
    }
    const top = pager.page(level[0].page);
    const target = pager.page(root);
    target.data.set(top.data);
    pager.markDirty(target);
    pager.free(top.number);
  }

  /* O índice da mesma forma: entradas em ordem, e a que não cabe numa folha sobe para o pai. */
  function bulkIndex(pager: Pager, root: number, keys: Value[][]): void {
    const entry = (record: Uint8Array, child: number | null) => {
      const head = child === null ? 0 : 4;
      const cell = new Uint8Array(head + varintLength(record.length) + record.length);
      if (child !== null) putU32(cell, 0, child);
      const at = head + putVarint(cell, head, record.length);
      cell.set(record, at);
      return cell;
    };
    let children: number[] = [];
    let separators: Uint8Array[] = [];
    let leaf: Page | null = null;
    for (const key of keys) {
      const record = ref.encodeRecord(key);
      if (!leaf) {
        leaf = pager.allocate();
        leaf.init(PageKind.INDEX_LEAF);
      }
      if (!leaf.insertCell(leaf.cellCount, entry(record, null))) {
        children.push(leaf.number);
        separators.push(record);
        leaf = null;
      }
    }
    children.push(leaf ? leaf.number : (() => { const p = pager.allocate(); p.init(PageKind.INDEX_LEAF); return p.number; })());
    while (children.length > 1) {
      const upChildren: number[] = [];
      const upSeparators: Uint8Array[] = [];
      let page: Page | null = null;
      for (let i = 0; i < children.length; i++) {
        if (!page) {
          page = pager.allocate();
          page.init(PageKind.INDEX_INTERIOR);
        }
        if (i === children.length - 1) {
          page.rightChild = children[i];
          upChildren.push(page.number);
        } else if (!page.insertCell(page.cellCount, entry(separators[i], children[i]))) {
          page.rightChild = children[i];
          upChildren.push(page.number);
          upSeparators.push(separators[i]);
          page = null;
        }
      }
      children = upChildren;
      separators = upSeparators;
    }
    const top = pager.page(children[0]);
    const target = pager.page(root);
    target.data.set(top.data);
    pager.markDirty(target);
    pager.free(top.number);
  }

  let challengeFile: Uint8Array | null = null;
  let indexedFile: Uint8Array | null = null;
  const SALES = 20000;
  const PLACES = 1000;

  /* Os dados dos desafios: 100 mil clientes com índice no nome, uma tabela de visitas para a
     junção e uma de vendas para o intervalo. Feitos uma vez por laboratório. */
  function challengeData(): Uint8Array {
    if (challengeFile) return challengeFile;
    challengeFile = withReference(() => {
      const d = new Database(new Disk(), 64);
      d.exec('CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, city INTEGER)');
      d.exec('CREATE INDEX customer_name ON customer(name)');
      d.exec('CREATE TABLE visit (id INTEGER PRIMARY KEY, city INTEGER, note TEXT)');
      d.exec('CREATE TABLE store (id INTEGER PRIMARY KEY, city INTEGER, name TEXT)');
      d.exec('CREATE TABLE sale (id INTEGER PRIMARY KEY, place INTEGER, points INTEGER, note TEXT)');
      d.exec('CREATE INDEX sale_place ON sale(place)');
      const pager = (d as any).connection('A').pager as Pager;
      const catalog = new Catalog(pager);
      const name = (i: number) => `client ${String((i * 7919) % 100000).padStart(5, '0')}`;
      const customers = Array.from({ length: 100000 }, (_, k) => ({ rowid: k + 1, values: [null, name(k + 1), (k * 31) % 500] as Value[] }));
      bulkTable(pager, catalog.table('customer').root, customers);
      bulkIndex(pager, catalog.indexes()[0].root, customers.map(c => [c.values[1], c.rowid]).sort((a, b) => compareKeys(a, b)));
      bulkTable(pager, catalog.table('visit').root, Array.from({ length: 300 }, (_, k) => ({ rowid: k + 1, values: [null, (k * 7) % 40, `visit ${k + 1}`] })));
      bulkTable(pager, catalog.table('store').root, Array.from({ length: 3000 }, (_, k) => ({ rowid: k + 1, values: [null, k % 600, `store ${k + 1} ${pad(40)}`] })));
      const sales = Array.from({ length: SALES }, (_, k) => ({ rowid: k + 1, values: [null, (k * 7919) % PLACES, (k * 13) % 50, `sale ${k + 1} ${pad(40)}`] as Value[] }));
      bulkTable(pager, catalog.table('sale').root, sales);
      bulkIndex(pager, catalog.indexes()[1].root, sales.map(s => [s.values[1], s.rowid]).sort((a, b) => compareKeys(a, b)));
      pager.flush();
      return d.disk.bytes();
    });
    return challengeFile;
  }

  /* Quantas páginas de uma árvore, contadas a partir da raiz. */
  function treePages(file: Uint8Array, root: number): number {
    const disk = Disk.fromBytes(file);
    let count = 0;
    const walk = (n: number) => {
      count++;
      const p = new ref.Page(n, disk.peek(n));
      if (p.isLeaf) return;
      for (let i = 0; i < p.cellCount; i++) walk(getU32(p.cell(i), 0));
      walk(p.rightChild);
    };
    walk(root);
    return count;
  }

  /* O arquivo dos desafios com um índice na coluna da junção, para mostrar o que ele custaria. */
  function indexedData(file: Uint8Array): Uint8Array {
    indexedFile = indexedFile ?? withReference(() => {
      const d = new Database(Disk.fromBytes(file), 64);
      d.exec('CREATE INDEX store_city ON store(city)');
      return d.disk.bytes();
    });
    return indexedFile;
  }

  /* Uma consulta com a referência e o cache frio: as páginas lidas e o plano. */
  function measured(file: Uint8Array, sql: string): { sql: string; reads: number; plan: string[] } {
    return withReference(() => {
      const d = new Database(Disk.fromBytes(file), capacity);
      const before = d.disk.reads;
      const r = d.exec(sql);
      return { sql, reads: d.disk.reads - before, plan: r.plan ?? [] };
    });
  }

  const CHALLENGES = ['row', 'name', 'cover', 'first', 'join', 'range', 'crash'];

  function challenge(id: string, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    if (id === 'crash') return JSON.stringify(crashChallenge());
    const file = challengeData();
    const byName = "SELECT id, city FROM customer WHERE name = 'client 31337'";
    const byRange = 'SELECT count(*), sum(points) FROM sale WHERE place < 200';
    /* `other`: a mesma pergunta por outro caminho, para comparar as páginas. */
    const queries: Record<string, { sql: string; budget: () => number; other?: () => { sql: string; reads: number; plan: string[] } }> = {
      row: { sql: 'SELECT * FROM customer WHERE id = 77777', budget: () => 4 },
      name: { sql: byName, budget: () => 8 },
      cover: { sql: "SELECT id FROM customer WHERE name = 'client 31337'", budget: () => 4, other: () => measured(file, byName) },
      first: { sql: 'SELECT * FROM customer ORDER BY id LIMIT 10', budget: () => 4 },
      join: {
        sql: 'SELECT v.id, s.id FROM visit v JOIN store s ON s.city = v.city',
        budget: () => 1 + treePages(file, rootOf(file, 'visit')) + treePages(file, rootOf(file, 'store')),
        other: () => measured(indexedData(file), 'SELECT v.id, s.id FROM visit v JOIN store s ON s.city = v.city'),
      },
      range: { sql: byRange, budget: () => 1 + treePages(file, rootOf(file, 'sale')), other: () => measured(file, byRange) },
    };
    const q = queries[id];
    if (!q) return JSON.stringify(null);
    const expected = withReference(() => new Database(Disk.fromBytes(file), capacity).exec(q.sql).rows);
    const cold = new Database(Disk.fromBytes(file), capacity);
    const before = cold.disk.reads;
    let rows: Row[] | null = null;
    let plan: string[] | null = null;
    let error: string | null = null;
    // Só o intervalo tem estatísticas, como se um ANALYZE tivesse passado por `sale`.
    if (id === 'range') {
      __stats = { sale: { pages: treePages(file, rootOf(file, 'sale')), index: 'sale_place', rows: SALES, bounds: Array.from({ length: 11 }, (_, i) => Math.min(i * PLACES / 10, PLACES - 1)) } };
    }
    try {
      const r = cold.exec(q.sql);
      rows = r.rows;
      plan = r.plan ?? null;
    } catch (e: any) {
      error = errorText(e);
    } finally {
      __stats = {};
    }
    const reads = cold.disk.reads - before;
    const budget = q.budget();
    const correct = rows !== null && JSON.stringify(rows) === JSON.stringify(expected);
    return JSON.stringify({ id, sql: q.sql, reads, budget, correct, passed: correct && reads <= budget, plan, error, rows: rows ? rows.length : 0, expectedRows: expected.length, other: q.other?.() ?? null });
  }

  function rootOf(file: Uint8Array, table: string): number {
    return withReference(() => new Catalog(new Pager(Disk.fromBytes(file), 64)).table(table).root);
  }

  /* Os três roteiros da Queda de energia no modo WAL, em todo ponto de corte. */
  function crashChallenge() {
    let total = 0;
    let survived = 0;
    let error: string | null = null;
    for (const name of Object.keys(SCENARIOS)) {
      const r = record(name, 'wal');
      if (r.error) {
        error = error ?? `${name}: ${r.error}`;
        continue;
      }
      for (let point = 0; point <= r.ops.length; point++) {
        for (const [lose, torn] of [[false, false], [true, false], [false, true]]) {
          total++;
          if (judge(r, filesAt(r, point, lose, torn), point).survived) survived++;
        }
      }
    }
    recording = null;
    return { id: 'crash', reads: total - survived, budget: 0, correct: error === null, passed: error === null && survived === total, total, survived, error };
  }

  return {
    open, exec, rollback, counts, pageCount, overview, page, tree, wal, bytes, walBytes,
    crashRecord, crashCut, crashAll, crashBytes, crashWAL,
    challenge, challenges: () => JSON.stringify(CHALLENGES),
  };
})();
