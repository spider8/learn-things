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

/* O editor como estava, para voltar a ele: outra página com outras peças, ou o fim do desafio. Os textos
   do desfazer se repetem (o depois de uma mudança é o antes da seguinte), e cada um vai uma vez só. */
type Session = {
  text: string;
  cursor: Pos;
  want: number;
  register: Register | null;
  lastFind: { key: string; ch: string } | null;
  lastChange: Change | null;
  modified: boolean;
  /* O texto gravado, em `texts`. */
  saved: number;
  texts: string[];
  done: [number, number, Pos][];
  undone: [number, number, Pos][];
};

/* Quantos caracteres de histórico uma sessão leva: num texto grande, as mudanças mais antigas ficam. */
const HISTORY_LIMIT = 20_000_000;

/* O que o Vim tem e este editor não: o fim da frase da linha de status, e o que mais o comando leria.
   Essas teclas são engolidas, para não virarem outros comandos: a linha inteira de uma busca, o
   registrador depois de ", o movimento depois de >. */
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
  /* Um comando que não existe aqui e ainda lê teclas, com as que já engoliu. */
  let skipping: { key: string; missing: Missing; typed: string[] } | null = null;
  /* O aviso da última tecla, na linha de status. */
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
    // O prazo de um laço já diz em qual peça foi.
    if (e?.name === 'PieceTimeout') return e.message;
    const where = /user\/([^:)\s]+)\.ts:(\d+)/.exec(String(e?.stack ?? ''));
    const place = where ? ` (${where[1]}.ts, ${t('line', 'linha')} ${where[2]})` : '';
    return `${e?.name ?? 'Error'}: ${e?.message ?? e}${place}`;
  }

  /* Quantas linhas e colunas cabem: mede uma letra e divide a área da tela. Fora da janela a página não tem
     tamanho: rolar para caber em nada deixaria o texto escondido quando ela voltasse. */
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

  /* Numa tela que cresceu, a vista volta o que der sem deixar espaço vazio no fim. */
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
    // A mensagem que não cabe entre o modo e a posição desce para uma linha só dela, inteira.
    statusBox.classList.remove('long');
    statusBox.classList.toggle('long', lineBox.scrollWidth > lineBox.clientWidth);
    hint.textContent = document.activeElement === reader ? '' : t('Click the editor to type.', 'Clique no editor para digitar.');
    post({ state: wellFormed(state()) });
  }

  /* Só muda o que mudou: o VoiceOver lê de novo tudo o que é escrito numa região viva. */
  function write(box: HTMLElement, text: string): void {
    if (box.textContent !== text) box.textContent = text;
  }

  /* A cópia do texto que o VoiceOver lê, com o cursor no mesmo lugar. */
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

  /* Engole a tecla se ela começa ou continua um comando que o Vim tem e este editor não. */
  function skip(k: string): boolean {
    if (!skipping) {
      const missing = Object.hasOwn(MISSING, k) ? MISSING[k] : undefined;
      const before = ed.pending[ed.pending.length - 1] ?? '';
      // Depois de g, i ou a, a tecla completa outro comando; depois de f ou t, é o caractere procurado.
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

  /* As teclas que ainda esperam o resto do comando. */
  function waiting(): string {
    return skipping ? skipping.key + skipping.typed.join('') : ed.pending.join('');
  }

  /* O comando engolido ainda espera teclas depois de k? */
  function reads({ key, missing, typed }: { key: string; missing: Missing; typed: string[] }, k: string): boolean {
    if (k === '<Esc>') return false;
    if (missing.takes === 'line') {
      // Apagar além do começo sai da busca, como no Vim.
      if (k === '<BS>') return typed.splice(-2).length > 1;
      return k !== '<CR>';
    }
    if (missing.takes === 'text') return true;
    // O operador que falta lê o mesmo que o d; dobrado (>>), ele pega a linha.
    return missing.takes === 'motion' && k !== key && __reference.parseCommand(['d', ...typed]).status === 'pending';
  }

  /* A tecla engolida também aparece na fita. */
  function record(k: string, beep: boolean): true {
    // Só o Esc acaba com o R, e o aluno precisa saber disso antes.
    if (skipping?.missing.takes === 'text') notice = `${lacks(skipping)}. ${t('Esc leaves it.', 'O Esc sai dele.')}`;
    ed.beeped = beep;
    ed.lastRange = null;
    ed.trace.push({ key: k, mode: 'normal', pending: waiting(), range: null, beep });
    if (ed.trace.length > 500) ed.trace.shift();
    return true;
  }

  /* No meio de uma inserção, o Esc a termina antes: ela vira uma mudança como as outras. */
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
    // Com uma tela antiga à mostra, a tecla só volta para a de agora.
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
    /* Troca a estrutura do buffer no meio da edição: o texto passa para a outra, e o resto do editor
       (cursor, desfazer, registrador, uma inserção aberta) nem percebe. */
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
    /* O editor inteiro, em JSON, para o restore desta página ou de outra. */
    save(): string {
      return JSON.stringify(save());
    },
    restore(session: string): void {
      const saved = JSON.parse(session);
      if (saved) restore(saved);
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
      reader.focus();
    },
    setSize(px: number): void {
      document.documentElement.style.setProperty('--size', `${px}px`);
      render();
    },
  };
})();
