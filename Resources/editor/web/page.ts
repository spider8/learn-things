/* The pocket Editor page: draws the screen with the layoutScreen piece, reads the keyboard with
   keyName and sends each key to the editor. Runs in WebKit, inside the app or alone in a browser,
   after the core, the pieces and `__pieces`, which is the reference with the learner's pieces in
   their place.

   In the app, the state after each key goes to the panel through `webkit.messageHandlers.editor`;
   outside it, the page works the same and just has nobody to talk to. */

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
  /* The range of the last operator among the keys on the tape, and the key that closed it. */
  range: (Range & { at: number }) | null;
  /* The tape key whose screen is showing, or null for the current one. */
  peek: number | null;
};

/* The screen right after a key, to go back to it on the tape. */
type Snapshot = { text: string; cursor: Pos; mode: string } | null;

/* The tape keeps the last 40 keys; a text larger than this one is not stored at every key. */
const TAPE = 40;
const SNAPSHOT_LIMIT = 200_000;

/* The editor as it was, to go back to it: another page with other pieces, or the end of the
   challenge. The undo texts repeat (the after of one change is the before of the next), and each
   one is stored only once. */
type Session = {
  text: string;
  cursor: Pos;
  want: number;
  register: Register | null;
  lastFind: { key: string; ch: string } | null;
  lastChange: Change | null;
  modified: boolean;
  /* The saved text, in `texts`. */
  saved: number;
  texts: string[];
  done: [number, number, Pos][];
  undone: [number, number, Pos][];
};

/* How many characters of history a session carries: with a large text, the oldest changes are left behind. */
const HISTORY_LIMIT = 20_000_000;

/* What Vim has and this editor does not: the end of the status line sentence, and what else the
   command would read. Those keys are swallowed, so they do not turn into other commands: the whole
   line of a search, the register after ", the motion after >. */
type Missing = { en: string; pt: string; takes?: 'line' | 'text' | 'key' | 'motion' };

const MISSING: Record<string, Missing> = {
  '/': { en: 'has no search', pt: 'não tem busca', takes: 'line' },
  '?': { en: 'has no search', pt: 'não tem busca', takes: 'line' },
  n: { en: 'has no search', pt: 'não tem busca' },
  N: { en: 'has no search', pt: 'não tem busca' },
  '*': { en: 'has no search', pt: 'não tem busca' },
  '#': { en: 'has no search', pt: 'não tem busca' },
  v: { en: 'has no Visual mode', pt: 'não tem o modo Visual' },
  V: { en: 'has no Visual mode', pt: 'não tem o modo Visual' },
  '<C-v>': { en: 'has no Visual mode', pt: 'não tem o modo Visual' },
  R: { en: 'has no Replace mode', pt: 'não tem o modo Substituição', takes: 'text' },
  r: { en: 'does not replace a single character', pt: 'não troca um caractere só', takes: 'key' },
  '"': { en: 'does not choose a register', pt: 'não escolhe registrador', takes: 'key' },
  q: { en: 'does not record macros', pt: 'não grava macros', takes: 'key' },
  '@': { en: 'does not run macros', pt: 'não roda macros', takes: 'key' },
  m: { en: 'does not set marks', pt: 'não põe marcas', takes: 'key' },
  "'": { en: 'does not go to marks', pt: 'não vai para marcas', takes: 'key' },
  '`': { en: 'does not go to marks', pt: 'não vai para marcas', takes: 'key' },
  z: { en: 'does not move the view', pt: 'não move a vista', takes: 'key' },
  Z: { en: 'does not close with ZZ', pt: 'não fecha com ZZ', takes: 'key' },
  '>': { en: 'does not indent lines', pt: 'não recua linhas', takes: 'motion' },
  '<': { en: 'does not indent lines', pt: 'não recua linhas', takes: 'motion' },
  '=': { en: 'does not indent lines', pt: 'não recua linhas', takes: 'motion' },
};

/* The first or last `n` UTF-16 units, or one less when the cut would split an emoji. */
function firstUnits(text: string, n: number): string {
  return text.codePointAt(n - 1)! > 0xffff ? text.slice(0, n - 1) : text.slice(0, n);
}

function lastUnits(text: string, n: number): string {
  const from = Math.max(0, text.length - n);
  return from > 0 && text.codePointAt(from - 1)! > 0xffff ? text.slice(from + 1) : text.slice(from);
}

/* An `x` on an emoji leaves half a pair in the text, and the app rejects the whole state because of
   it: half a pair travels as the � character. */
function wellFormed<T>(value: T): T {
  return JSON.parse(JSON.stringify(value), (_, v) => (typeof v === 'string' ? (v as any).toWellFormed() : v));
}

var __page = (() => {
  const P: TestPieces = __pieces;
  const editorBox = document.getElementById('editor')!;
  const screen = document.getElementById('screen')!;
  const reader = document.getElementById('reader') as HTMLTextAreaElement;
  const statusBox = document.getElementById('status')!;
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
  /* A command that does not exist here and is still reading keys, with the ones it has already swallowed. */
  let skipping: { key: string; missing: Missing; typed: string[] } | null = null;
  /* The last key's notice, on the status line. */
  let notice = '';

  const t = (en: string, pt: string) => (lang === 'pt' ? pt : en);
  const post = (message: unknown) => (window as any).webkit?.messageHandlers?.editor?.postMessage(message);

  function open(text: string, cursor: Pos = { row: 0, col: 0 }): void {
    error = null;
    snaps = [];
    peek = null;
    skipping = null;
    notice = '';
    try {
      ed = new Editor(text, P, kind);
      ed.cursor = { row: Math.min(cursor.row, ed.doc.lineCount() - 1), col: 0 };
      ed.cursor = { row: ed.cursor.row, col: Math.max(0, Math.min(cursor.col, ed.doc.lineLength(ed.cursor.row) - 1)) };
      ed.want = ed.cursor.col;
      if (lang === 'pt') {
        ed.say = {
          unknown: line => `E492: Não é um comando do editor: ${line}`,
          written: lines => `${lines}L ${lines === 1 ? 'gravada' : 'gravadas'}`,
          unsaved: 'E37: Alterações não gravadas (adicione ! para forçar)',
        };
      }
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
    // A loop's deadline already says which piece it was in.
    if (e?.name === 'PieceTimeout') return e.message;
    const where = /user\/([^:)\s]+)\.ts:(\d+)/.exec(String(e?.stack ?? ''));
    const place = where ? ` (${where[1]}.ts, ${t('line', 'linha')} ${where[2]})` : '';
    return `${e?.name ?? 'Error'}: ${e?.message ?? e}${place}`;
  }

  /* How many rows and columns fit: measures a letter and divides the screen area. Outside the
     window the page has no size: scrolling to fit into nothing would leave the text hidden when it
     came back. */
  function measure(): { width: number; height: number } | null {
    if (screen.clientWidth === 0 || screen.clientHeight === 0) return null;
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

  /* On a screen that grew, the view moves back as far as it can without leaving empty space at the end. */
  function pullBack(size: { width: number; height: number }): void {
    const top = Math.min(view.top, Math.max(0, ed.doc.lineCount() - size.height));
    let widest = 0;
    for (let row = top; row < Math.min(top + size.height, ed.doc.lineCount()); row++) {
      const line = ed.doc.line(row);
      widest = Math.max(widest, __reference.screenColumn(line, line.length));
    }
    view = { top, left: Math.min(view.left, Math.max(0, widest - size.width)), ...size };
  }

  function render(): void {
    const size = measure();
    screen.textContent = '';
    if (!ed || !size) {
      status();
      return;
    }
    if (size.width > view.width || size.height > view.height) pullBack(size);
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
    mirror(doc, cursor);
    status();
  }

  /* A screen row: the text, the cursor and, right after a y, the copied passage. */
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
    if (peek === null || !snaps[peek]) write(modeBox, mode);
    const searching = skipping?.missing.takes === 'line' ? waiting() : '';
    lineBox.classList.toggle('error', error !== null || (!searching && notice !== '') || (ed?.message ?? '').startsWith('E'));
    const snap = peek === null ? null : snaps[peek];
    if (snap) {
      const keys = ed.trace.slice(-TAPE);
      const last = keys[peek!]?.key ?? '';
      const name = last === ' ' ? '<Space>' : last;
      write(modeBox, t('TAPE', 'FITA'));
      write(lineBox, t(`After the key ${name}. Press any key to come back.`,
                       `Depois da tecla ${name}. Aperte uma tecla para voltar.`));
      whereBox.textContent = `${snap.cursor.row + 1},${snap.cursor.col + 1}`;
    } else {
      write(lineBox, error ?? (ed?.mode === 'command' ? ':' + ed.cmdline : searching || notice || (ed?.message ?? '')));
      whereBox.textContent = ed ? `${waiting()}   ${ed.modified ? '[+] ' : ''}${ed.cursor.row + 1},${ed.cursor.col + 1}` : '';
    }
    // The message that does not fit between the mode and the position moves down to a line of its own, whole.
    statusBox.classList.remove('long');
    statusBox.classList.toggle('long', lineBox.scrollWidth > lineBox.clientWidth);
    hint.textContent = document.activeElement === reader ? '' : t('Click the editor to type.', 'Clique no editor para digitar.');
    post({ state: wellFormed(state()) });
  }

  /* Only changes what changed: VoiceOver reads again everything written into a live region. */
  function write(box: HTMLElement, text: string): void {
    if (box.textContent !== text) box.textContent = text;
  }

  /* The copy of the text that VoiceOver reads, with the cursor in the same place. */
  function mirror(doc: Doc, cursor: Pos): void {
    const text = doc.length > SNAPSHOT_LIMIT ? t('The text is too long to be read here.', 'O texto é longo demais para ser lido aqui.') : doc.text();
    if (reader.value !== text) reader.value = text;
    const at = Math.min(doc.offset(cursor), text.length);
    if (reader.selectionStart !== at || reader.selectionEnd !== at) reader.setSelectionRange(at, at);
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
      pending: waiting(),
      cursor: ed.cursor,
      want: Number.isFinite(ed.want) ? ed.want : -1,
      lines: ed.doc.lineCount(),
      length: ed.doc.length,
      register: ed.register,
      message: notice || ed.message,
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
    notice = '';
    try {
      if (!skip(k)) {
        const typed = [...ed.pending, k];
        const normal = ed.mode === 'normal';
        ed.key(k);
        if (normal && ed.beeped && P.parseCommand(typed).status === 'invalid') {
          notice = t(`${typed.join('')} is not a command of this editor`, `${typed.join('')} não é um comando deste editor`);
        }
      }
    } catch (e) {
      error = describe(e);
    }
    const text = ed.doc.text();
    snaps.push(text.length <= SNAPSHOT_LIMIT ? { text, cursor: ed.cursor, mode: ed.mode } : null);
    if (snaps.length > TAPE) snaps.shift();
    // After a y, the copied passage highlights for a moment.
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

  /* Swallows the key if it starts or continues a command that Vim has and this editor does not. */
  function skip(k: string): boolean {
    if (!skipping) {
      const missing = Object.hasOwn(MISSING, k) ? MISSING[k] : undefined;
      const before = ed.pending[ed.pending.length - 1] ?? '';
      // After g, i or a, the key completes another command; after f or t, it is the character being
      // searched for.
      if (!missing || ed.mode !== 'normal' || 'gia'.includes(before || '-')) return false;
      if (P.parseCommand([...ed.pending, k]).status !== 'invalid') return false;
      ed.pending = [];
      skipping = { key: k, missing, typed: [] };
      if (missing.takes) return record(k, false);
    } else {
      skipping.typed.push(k);
      if (reads(skipping, k)) return record(k, false);
    }
    notice = lacks(skipping);
    skipping = null;
    return record(k, true);
  }

  function lacks({ key, missing }: { key: string; missing: Missing }): string {
    return t(`${key}: this editor ${missing.en}`, `${key}: este editor ${missing.pt}`);
  }

  /* The keys still waiting for the rest of the command. */
  function waiting(): string {
    return skipping ? skipping.key + skipping.typed.join('') : ed.pending.join('');
  }

  /* Does the swallowed command still expect keys after k? */
  function reads({ key, missing, typed }: { key: string; missing: Missing; typed: string[] }, k: string): boolean {
    if (k === '<Esc>') return false;
    if (missing.takes === 'line') {
      // Deleting past the start leaves the search, as in Vim.
      if (k === '<BS>') return typed.splice(-2).length > 1;
      return k !== '<CR>';
    }
    if (missing.takes === 'text') return true;
    // The missing operator reads the same as d; doubled (>>), it takes the line.
    return missing.takes === 'motion' && k !== key && __reference.parseCommand(['d', ...typed]).status === 'pending';
  }

  /* The swallowed key also shows up on the tape. */
  function record(k: string, beep: boolean): true {
    // Only Esc ends R, and the learner needs to know that beforehand.
    if (skipping?.missing.takes === 'text') notice = `${lacks(skipping)}. ${t('Esc leaves it.', 'O Esc sai dele.')}`;
    ed.beeped = beep;
    ed.lastRange = null;
    ed.trace.push({ key: k, mode: 'normal', pending: waiting(), range: null, beep });
    if (ed.trace.length > 500) ed.trace.shift();
    return true;
  }

  /* In the middle of an insertion, Esc ends it first: it becomes a change like the others. */
  function save(): Session | null {
    if (!ed) return null;
    if (ed.mode === 'insert') ed.key('<Esc>');
    const texts: string[] = [];
    const index = new Map<string, number>();
    const at = (text: string) => {
      let i = index.get(text);
      if (i === undefined) {
        i = texts.push(text) - 1;
        index.set(text, i);
      }
      return i;
    };
    let room = HISTORY_LIMIT;
    const pack = (edits: Edit[]) => {
      const kept: [number, number, Pos][] = [];
      for (let i = edits.length - 1; i >= 0; i--) {
        const { before, after, cursor } = edits[i];
        if ((room -= before.length) < 0) break;
        kept.unshift([at(before), at(after), cursor]);
      }
      return kept;
    };
    const done = pack(ed.history.done);
    const undone = pack(ed.history.undone);
    const saved = at(ed.savedText);
    return {
      text: ed.content(), cursor: ed.cursor, want: Number.isFinite(ed.want) ? ed.want : -1, register: ed.register,
      lastFind: ed.lastFind, lastChange: ed.lastChange, modified: ed.modified, saved, texts, done, undone,
    };
  }

  function restore(s: Session): void {
    open(s.text, s.cursor);
    if (!ed) return;
    const unpack = (edits: [number, number, Pos][]): Edit[] => edits.map(([before, after, cursor]) => ({ before: s.texts[before], after: s.texts[after], cursor }));
    ed.want = s.want < 0 ? Infinity : s.want;
    ed.register = s.register;
    ed.lastFind = s.lastFind;
    ed.lastChange = s.lastChange;
    ed.modified = s.modified;
    ed.savedText = s.texts[s.saved];
    ed.history.done = unpack(s.done);
    ed.history.undone = unpack(s.undone);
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
    // With an old screen showing, the key only goes back to the current one.
    if (peek !== null) {
      peek = null;
      render();
      return;
    }
    press(k);
  });
  reader.addEventListener('focus', render);
  reader.addEventListener('blur', render);
  editorBox.addEventListener('focus', () => reader.focus());
  screen.addEventListener('mousedown', e => {
    e.preventDefault();
    reader.focus();
  });
  new ResizeObserver(() => render()).observe(screen);

  return {
    start(text: string, language: string, buffer: BufferKind = 'pieces'): void {
      lang = language;
      kind = buffer;
      document.documentElement.lang = language;
      reader.setAttribute('aria-label', t('Text of the editor', 'Texto do editor'));
      open(text);
      reader.focus();
    },
    /* Swaps the buffer structure in the middle of editing: the text moves to the other one, and the
       rest of the editor (cursor, undo, register, an open insertion) does not even notice. */
    setBuffer(next: BufferKind): void {
      try {
        if (ed) ed.doc = new Doc(ed.doc.text(), P, next);
        kind = next;
      } catch (e) {
        error = describe(e);
      }
      render();
    },
    reset(text: string): void {
      open(text);
    },
    /* The whole editor, in JSON, for the restore of this page or another. */
    save(): string {
      return JSON.stringify(save());
    },
    restore(session: string): void {
      const saved = JSON.parse(session);
      if (saved) restore(saved);
    },
    /* The file as :w would write it. */
    content(): string {
      return ed ? ed.content() : '';
    },
    /* Shows the screen right after tape key `index` (counted as in `keys`); null goes back to the
       current one. */
    peek(index: number | null): void {
      peek = index === null || !snaps[index] ? null : index;
      render();
    },
    send(notation: string): void {
      for (const k of P.parseKeys(notation)) press(k);
    },
    focus(): void {
      reader.focus();
    },
    setSize(px: number): void {
      document.documentElement.style.setProperty('--size', `${px}px`);
      render();
    },
  };
})();
