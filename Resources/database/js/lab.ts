/* O laboratório Banco de bolso: um banco que vive entre um comando e outro, e o que a tela precisa
   saber dele. A tela lê o arquivo, e não a memória das peças: decodifica os bytes do disco com as
   funções de referência, guardadas aqui antes de as peças do aluno entrarem, para mostrar o que
   está gravado de fato. Tudo volta como JSON, que o Swift decodifica. */

var __lab = (() => {
  const ref = { decodeRecord, getVarint, Page, compareValues };
  let db = new Database(new Disk(), 16);
  let capacity = 16;
  /* As mudanças do último comando que a tela ainda não viu: páginas lidas, escritas, divididas. */
  const LIMIT = 600;

  function open(bytes: Uint8Array | null, pages: number): void {
    capacity = pages;
    db = new Database(bytes && bytes.length > 0 ? Disk.fromBytes(bytes) : new Disk(), capacity);
    if (db.disk.pageCount() === 1 && getU32(db.disk.peek(1), Header.CHANGE_COUNTER) === 0) db.pager.flush();
  }

  function exec(sql: string, lang: string): string {
    __lang = lang === 'pt' ? 'pt' : 'en';
    const reads = db.disk.reads;
    const writes = db.disk.writes;
    __trace.events = [];
    __trace.on = true;
    let out: Record<string, unknown>;
    try {
      const r = db.exec(sql);
      out = { ok: true, columns: r.columns, rows: r.rows.slice(0, 200), total: r.rows.length, message: r.message ?? null, plan: r.plan ?? null };
    } catch (e: any) {
      rollback();
      out = { ok: false, error: e instanceof SQLError ? e.message : `${e?.name ?? 'Error'}: ${e?.message ?? e}`, sqlError: e instanceof SQLError };
    } finally {
      __trace.on = false;
    }
    const events = __trace.events;
    out.events = events.slice(0, LIMIT);
    out.eventsDropped = Math.max(events.length - LIMIT, 0);
    out.reads = db.disk.reads - reads;
    out.writes = db.disk.writes - writes;
    return JSON.stringify(out);
  }

  /* O comando que falhou não deixa nada: o pager só grava no flush do fim do comando, então
     basta esquecer o cache e reabrir o mesmo disco. É também o que o Swift chama depois de um
     comando interrompido pelo prazo. */
  function rollback(): void {
    db = new Database(db.disk, capacity);
  }

  /* Quantas linhas cada tabela tem, para comparar com o que o SQLite conta. */
  function counts(): string {
    const out: Record<string, number> = {};
    for (const entry of schema()) {
      if (entry.type !== 'table') continue;
      try {
        out[entry.name] = db.exec(`SELECT * FROM ${entry.name}`).rows.length;
      } catch {
        out[entry.name] = -1;
      }
    }
    return JSON.stringify(out);
  }

  /* Que árvore usa cada página: a raiz de cada tabela e índice, descendo pelos filhos. */
  function owners(): Map<number, string> {
    const map = new Map<number, string>([[1, 'sqlite_schema']]);
    const walk = (n: number, name: string, depth: number) => {
      if (depth > 12 || n < 1 || n > db.disk.pageCount()) return;
      map.set(n, name);
      const page = new ref.Page(n, db.disk.peek(n));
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
    let trunk = getU32(db.disk.peek(1), Header.FIRST_FREELIST_TRUNK);
    while (trunk !== 0 && !free.has(trunk) && trunk <= db.disk.pageCount()) {
      free.add(trunk);
      const data = db.disk.peek(trunk);
      const leaves = Math.min(getU32(data, 4), PAGE_SIZE / 4 - 2);
      for (let i = 0; i < leaves; i++) free.add(getU32(data, 8 + 4 * i));
      trunk = getU32(data, 0);
    }
    return free;
  }

  function schema(): { type: string; name: string; table: string; root: number; sql: string }[] {
    const out: { type: string; name: string; table: string; root: number; sql: string }[] = [];
    const walk = (n: number, depth: number) => {
      if (depth > 12) return;
      const page = new ref.Page(n, db.disk.peek(n));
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

  function overview(): string {
    const first = db.disk.peek(1);
    const own = owners();
    const free = freePages();
    const pages = [];
    for (let n = 1; n <= db.disk.pageCount(); n++) {
      if (free.has(n)) {
        pages.push({ n, kind: 0, owner: null, cells: 0, used: 0, free: PAGE_SIZE });
        continue;
      }
      const page = new ref.Page(n, db.disk.peek(n));
      const kind = page.kind;
      const known = kind === 2 || kind === 5 || kind === 10 || kind === 13;
      const room = known ? page.freeSpace() : 0;
      pages.push({ n, kind: known ? kind : -1, owner: own.get(n) ?? null, cells: known ? page.cellCount : 0, used: PAGE_SIZE - room, free: room });
    }
    return JSON.stringify({
      pageCount: db.disk.pageCount(),
      changeCounter: getU32(first, Header.CHANGE_COUNTER),
      schemaCookie: getU32(first, Header.SCHEMA_COOKIE),
      freeCount: getU32(first, Header.FREELIST_COUNT),
      schema: schema().map(({ type, name, table, root, sql }) => ({ type, name, table, root, sql })),
      pages,
    });
  }

  function short(v: Value): string {
    if (v === null) return 'NULL';
    if (typeof v === 'string') return JSON.stringify(v.length > 24 ? v.slice(0, 24) + '…' : v);
    return String(v);
  }

  /* Uma página por dentro: as áreas, as células decodificadas e os bytes. */
  function page(n: number): string {
    if (n < 1 || n > db.disk.pageCount()) return JSON.stringify(null);
    const data = db.disk.peek(n);
    const hex = Array.from(data, b => b.toString(16).padStart(2, '0')).join('');
    if (freePages().has(n)) {
      return JSON.stringify({ n, kind: 0, trunk: isTrunk(n), hex, start: 0, headerSize: 0, cellCount: 0, contentStart: PAGE_SIZE, free: PAGE_SIZE, rightChild: null, cells: [] });
    }
    const p = new ref.Page(n, data);
    const known = p.kind === 2 || p.kind === 5 || p.kind === 10 || p.kind === 13;
    if (!known) return JSON.stringify({ n, kind: -1, hex, start: p.start, headerSize: 0, cellCount: 0, contentStart: PAGE_SIZE, free: 0, rightChild: null, cells: [] });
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
        text = `⚠ ${e?.message ?? e}`;
      }
      cells.push({ i, offset, size: cell.length, child, text });
    }
    return JSON.stringify({
      n, kind: p.kind, hex, start: p.start, headerSize: p.headerSize, cellCount: p.cellCount,
      contentStart: getU16(data, p.start + 5), free: p.freeSpace(), rightChild: p.isLeaf ? null : p.rightChild, cells,
    });
  }

  function isTrunk(n: number): boolean {
    let trunk = getU32(db.disk.peek(1), Header.FIRST_FREELIST_TRUNK);
    const seen = new Set<number>();
    while (trunk !== 0 && !seen.has(trunk)) {
      if (trunk === n) return true;
      seen.add(trunk);
      trunk = getU32(db.disk.peek(trunk), 0);
    }
    return false;
  }

  /* A árvore a partir de uma raiz, para desenhar: cada nó com as chaves que cabem num rótulo. */
  function tree(root: number): string {
    const node = (n: number, depth: number): unknown => {
      const p = new ref.Page(n, db.disk.peek(n));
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

  function bytes(): Uint8Array {
    return db.disk.bytes();
  }

  return { open, exec, rollback, counts, overview, page, tree, bytes };
})();
