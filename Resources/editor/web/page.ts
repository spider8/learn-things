/* A página do Editor de bolso: desenha a tela com a peça layoutScreen, lê o teclado com a keyName
   e manda cada tecla ao editor. Roda no WebKit, dentro do app ou sozinha num navegador, depois do
   núcleo, das peças e de `__pieces`, que é a referência com as peças do aluno no lugar.

   No app, o estado depois de cada tecla vai para o painel por `webkit.messageHandlers.editor`;
   fora dele, a página funciona igual e só não tem com quem falar. */

type BufferPicture =
  | { kind: 'lines'; lines: number }
  | { kind: 'gap'; size: number; gapStart: number; gapEnd: number; before: string; after: string }
  | { kind: 'pieces'; original: number; added: number; pieces: { source: string; start: number; length: number; text: string }[] }
  | { kind: 'unknown' };

type PageState = {
  mode: string;
  pending: string;
  cursor: Pos;
  want: number;
  lines: number;
  length: number;
  register: Register | null;
  message: string;
  error: string | null;
  modified: boolean;
  buffer: BufferPicture;
  undo: number;
  redo: number;
  dot: string | null;
  keys: { key: string; mode: string; pending: string; beep: boolean }[];
  /* O trecho do último operador entre as teclas da fita, e a tecla que o fechou. */
  range: (Range & { at: number }) | null;
  /* A tecla da fita cuja tela está à mostra, ou null para a de agora. */
  peek: number | null;
};

/* A tela logo depois de uma tecla, para voltar a ela na fita. */
type Snapshot = { text: string; cursor: Pos; mode: string } | null;

/* A fita guarda as últimas 40 teclas; um texto maior que este não é guardado a cada tecla. */
const TAPE = 40;
const SNAPSHOT_LIMIT = 200_000;

/* As primeiras ou as últimas `n` unidades UTF-16, ou uma a menos quando o corte partiria um emoji. */
function firstUnits(text: string, n: number): string {
  return text.codePointAt(n - 1)! > 0xffff ? text.slice(0, n - 1) : text.slice(0, n);
}

function lastUnits(text: string, n: number): string {
  const from = Math.max(0, text.length - n);
  return from > 0 && text.codePointAt(from - 1)! > 0xffff ? text.slice(from + 1) : text.slice(from);
}

/* Um `x` num emoji deixa meio par no texto, e o app recusa o estado inteiro por causa dele: meio par
   viaja como o caractere �. */
function wellFormed<T>(value: T): T {
  return JSON.parse(JSON.stringify(value), (_, v) => (typeof v === 'string' ? (v as any).toWellFormed() : v));
}

var __page = (() => {
  const P: TestPieces = __pieces;
  const editorBox = document.getElementById('editor')!;
  const screen = document.getElementById('screen')!;
  const modeBox = document.getElementById('mode')!;
  const lineBox = document.getElementById('line')!;
  const whereBox = document.getElementById('where')!;
  const hint = document.getElementById('hint')!;

  let lang = 'en';
  let kind: BufferKind = 'pieces';
  let ed: Editor;
  let view: View = { top: 0, left: 0, width: 80, height: 24 };
  let error: string | null = null;
  let flash: Range | null = null;
  let flashTimer = 0;
  let snaps: Snapshot[] = [];
  let peek: number | null = null;

  const t = (en: string, pt: string) => (lang === 'pt' ? pt : en);
  const post = (message: unknown) => (window as any).webkit?.messageHandlers?.editor?.postMessage(message);

  function open(text: string, cursor: Pos = { row: 0, col: 0 }): void {
    error = null;
    snaps = [];
    peek = null;
    try {
      ed = new Editor(text, P, kind);
      ed.cursor = { row: Math.min(cursor.row, ed.doc.lineCount() - 1), col: 0 };
      ed.cursor = { row: ed.cursor.row, col: Math.max(0, Math.min(cursor.col, ed.doc.lineLength(ed.cursor.row) - 1)) };
      ed.want = ed.cursor.col;
      ed.onWrite = content => {
        post({ write: content });
        return null;
      };
      ed.onQuit = () => {
        ed.message = t('There is no window to close here: :w keeps the text.', 'Aqui não há janela para fechar: o :w guarda o texto.');
      };
    } catch (e) {
      error = describe(e);
    }
    view = { ...view, top: 0, left: 0 };
    render();
  }

  function describe(e: any): string {
    const where = /user\/([^:)\s]+)\.ts:(\d+)/.exec(String(e?.stack ?? ''));
    const place = where ? ` (${where[1]}.ts, ${t('line', 'linha')} ${where[2]})` : '';
    return `${e?.name ?? 'Error'}: ${e?.message ?? e}${place}`;
  }

  /* Quantas linhas e colunas cabem: mede uma letra e divide a área da tela. */
  function measure(): { width: number; height: number } {
    const probe = document.createElement('span');
    probe.textContent = 'MMMMMMMMMM';
    probe.style.visibility = 'hidden';
    screen.appendChild(probe);
    const cell = probe.getBoundingClientRect().width / 10;
    probe.remove();
    const style = getComputedStyle(screen);
    const line = parseFloat(style.lineHeight) || 20;
    const width = screen.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
    const height = screen.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom);
    return { width: Math.max(10, Math.floor(width / Math.max(cell, 1))), height: Math.max(3, Math.floor(height / line)) };
  }

  function render(): void {
    const size = measure();
    screen.textContent = '';
    if (!ed) {
      status();
      return;
    }
    const snap = peek === null ? null : snaps[peek];
    let doc = ed.doc;
    let cursor = ed.cursor;
    let mode = ed.mode as string;
    if (snap) {
      try {
        doc = new Doc(snap.text, P, kind);
        cursor = snap.cursor;
        mode = snap.mode;
      } catch (e) {
        error = describe(e);
      }
    }
    let shown: Screen;
    try {
      shown = P.layoutScreen(doc, { ...view, ...size }, cursor);
      if (!snap) view = shown.view;
    } catch (e) {
      error = describe(e);
      status();
      return;
    }
    editorBox.classList.toggle('peeking', snap !== null && snap !== undefined);
    shown.rows.forEach((text, r) => {
      const row = document.createElement('div');
      row.className = 'row';
      const docRow = shown.view.top + r;
      if (docRow >= doc.lineCount()) {
        row.classList.add('past');
        row.textContent = text;
      } else {
        paintRow(row, text, docRow, r === shown.cursor.row ? shown.cursor.col : -1, mode, snap ? null : flash);
      }
      screen.appendChild(row);
    });
    status();
  }

  /* Uma linha da tela: o texto, o cursor e, logo depois de um y, o trecho copiado. */
  function paintRow(row: HTMLElement, text: string, docRow: number, cursorCol: number, mode: string, lit: Range | null): void {
    const marked = flashColumns(lit, docRow, text.length);
    const width = Math.max(text.length, cursorCol + 1);
    let run = '';
    let runClass = '';
    const flush = () => {
      if (!run) return;
      if (runClass) {
        const span = document.createElement('span');
        span.className = runClass;
        span.textContent = run;
        row.appendChild(span);
      } else {
        row.appendChild(document.createTextNode(run));
      }
      run = '';
    };
    for (let x = 0; x < width; x++) {
      const ch = text[x] ?? ' ';
      let cls = x === cursorCol ? (mode === 'insert' ? 'cursor insert' : 'cursor') : marked(x) ? 'range' : '';
      if (cls !== runClass || x === cursorCol) {
        flush();
        runClass = cls;
      }
      run += ch;
      if (x === cursorCol) {
        flush();
        runClass = '';
      }
    }
    flush();
  }

  function flashColumns(lit: Range | null, docRow: number, width: number): (x: number) => boolean {
    if (!lit) return () => false;
    if (lit.kind === 'lines') {
      const inside = docRow >= lit.first && docRow <= lit.last;
      return () => inside;
    }
    const { start, end } = lit;
    if (docRow < start.row || docRow > end.row) return () => false;
    const line = ed.doc.line(docRow);
    const from = docRow === start.row ? P.screenColumn(line, start.col) - view.left : 0;
    const to = docRow === end.row ? P.screenColumn(line, end.col) - view.left : width + 1;
    return x => x >= from && x < to;
  }

  function status(): void {
    const mode = !ed ? '' : ed.mode === 'insert' ? t('INSERT', 'INSERÇÃO') : ed.mode === 'command' ? '' : 'NORMAL';
    modeBox.textContent = mode;
    lineBox.classList.toggle('error', error !== null || (ed?.message ?? '').startsWith('E'));
    const snap = peek === null ? null : snaps[peek];
    if (snap) {
      const keys = ed.trace.slice(-TAPE);
      modeBox.textContent = t('TAPE', 'FITA');
      lineBox.textContent = t(`After the key ${keys[peek!]?.key ?? ''}. Press any key to come back.`,
                              `Depois da tecla ${keys[peek!]?.key ?? ''}. Aperte uma tecla para voltar.`);
      whereBox.textContent = `${snap.cursor.row + 1},${snap.cursor.col + 1}`;
    } else {
      lineBox.textContent = error ?? (ed?.mode === 'command' ? ':' + ed.cmdline : ed?.message ?? '');
      whereBox.textContent = ed ? `${ed.pending.join('')}   ${ed.cursor.row + 1},${ed.cursor.col + 1}` : '';
    }
    hint.textContent = document.activeElement === editorBox ? '' : t('Click the editor to type.', 'Clique no editor para digitar.');
    post({ state: wellFormed(state()) });
  }

  function bufferPicture(): BufferPicture {
    const b: any = ed.doc.buffer;
    if (kind === 'lines' && Array.isArray(b.lines)) return { kind: 'lines', lines: b.lines.length };
    if (kind === 'gap' && Array.isArray(b.chars)) {
      const chars: string[] = b.chars;
      return {
        kind: 'gap', size: chars.length, gapStart: b.gapStart, gapEnd: b.gapEnd,
        before: lastUnits(chars.slice(Math.max(0, b.gapStart - 25), b.gapStart).join(''), 24),
        after: firstUnits(chars.slice(b.gapEnd, b.gapEnd + 25).join(''), 24),
      };
    }
    if (kind === 'pieces' && Array.isArray(b.pieces)) {
      return {
        kind: 'pieces',
        original: String(b.original ?? '').length,
        added: String(b.added ?? '').length,
        pieces: b.pieces.slice(0, 200).map((p: any) => {
          const source = p.source === 'added' ? String(b.added) : String(b.original);
          return { source: String(p.source), start: p.start, length: p.length, text: firstUnits(source.slice(p.start, p.start + p.length), 40) };
        }),
      };
    }
    return { kind: 'unknown' };
  }

  function state(): PageState | null {
    if (!ed) return null;
    let dot: string | null = null;
    try {
      if (ed.lastChange) dot = P.dotKeys(ed.lastChange, null).join('');
    } catch {
      dot = null;
    }
    return {
      mode: ed.mode,
      pending: ed.pending.join(''),
      cursor: ed.cursor,
      want: Number.isFinite(ed.want) ? ed.want : -1,
      lines: ed.doc.lineCount(),
      length: ed.doc.length,
      register: ed.register,
      message: ed.message,
      error,
      modified: ed.modified,
      buffer: bufferPicture(),
      undo: ed.history.done.length,
      redo: ed.history.undone.length,
      dot,
      keys: ed.trace.slice(-TAPE).map(e => ({ key: e.key, mode: e.mode, pending: e.pending, beep: e.beep })),
      range: lastRange(),
      peek: peek !== null && snaps[peek] ? peek : null,
    };
  }

  function lastRange(): (Range & { at: number }) | null {
    const keys = ed.trace.slice(-TAPE);
    for (let i = keys.length - 1; i >= 0; i--) {
      const range = keys[i].range;
      if (range) return { ...range, at: i };
    }
    return null;
  }

  function press(k: string): void {
    if (!ed) return;
    peek = null;
    const before = ed.doc.text();
    error = null;
    try {
      ed.key(k);
    } catch (e) {
      error = describe(e);
    }
    const text = ed.doc.text();
    snaps.push(text.length <= SNAPSHOT_LIMIT ? { text, cursor: ed.cursor, mode: ed.mode } : null);
    if (snaps.length > TAPE) snaps.shift();
    // Depois de um y, o trecho copiado acende por um instante.
    clearTimeout(flashTimer);
    flash = ed.lastRange && ed.mode === 'normal' && ed.doc.text() === before ? ed.lastRange : null;
    if (flash) {
      flashTimer = window.setTimeout(() => {
        flash = null;
        render();
      }, 450);
    }
    render();
  }

  editorBox.addEventListener('keydown', e => {
    let k: string | null;
    try {
      k = P.keyName(e);
    } catch (err) {
      error = describe(err);
      render();
      return;
    }
    if (k === null) return;
    e.preventDefault();
    press(k);
  });
  editorBox.addEventListener('focus', render);
  editorBox.addEventListener('blur', render);
  screen.addEventListener('mousedown', e => {
    e.preventDefault();
    editorBox.focus();
  });
  new ResizeObserver(() => render()).observe(screen);

  return {
    start(text: string, language: string, buffer: BufferKind = 'pieces'): void {
      lang = language;
      kind = buffer;
      document.documentElement.lang = language;
      editorBox.setAttribute('aria-label', t('Editor', 'Editor'));
      open(text);
      editorBox.focus();
    },
    /* Troca a estrutura do buffer mantendo o texto e o cursor. */
    setBuffer(next: BufferKind): void {
      kind = next;
      open(ed ? ed.doc.text() : '', ed?.cursor);
    },
    reset(text: string): void {
      open(text);
    },
    /* O arquivo como :w gravaria. */
    content(): string {
      return ed ? ed.content() : '';
    },
    /* Mostra a tela logo depois da tecla `index` da fita (contada como em `keys`); null volta
       para a de agora. */
    peek(index: number | null): void {
      peek = index === null || !snaps[index] ? null : index;
      render();
    },
    send(notation: string): void {
      for (const k of P.parseKeys(notation)) press(k);
    },
    focus(): void {
      editorBox.focus();
    },
    setSize(px: number): void {
      document.documentElement.style.setProperty('--size', `${px}px`);
      render();
    },
  };
})();
