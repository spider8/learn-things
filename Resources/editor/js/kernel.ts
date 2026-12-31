/* What comes ready-made in the pocket editor: the positions, Vim's character-by-character stepping,
   the document that joins a buffer and the line index, and the loop that takes each key to the
   pieces. The pieces (pieces.ts) run on top of this, and Editor receives them in an object P: in
   the tests, the learner's piece and the other reference ones; in the lab, the ones the learner
   chose. */

/* Row and column, counting from 0. The column counts JavaScript UTF-16 units. */
type Pos = { row: number; col: number };

type Kind = 'exclusive' | 'inclusive' | 'linewise';

/* What a motion returns: where the cursor goes, what kind of range it covers, the desired column
   after it, and whether it succeeded. A motion that fails (ok: false) may have moved a little
   before failing, like Vim: the cursor goes to `to` and the operator is canceled. */
type Motion = { to: Pos; kind: Kind; want: number; ok: boolean };

/* What the editor knows when moving: the motion key, the count (null when there is none), the
   desired column, the pending operator, the f/t character and the last f/t search, for ; and ,. */
type MotionContext = {
  key: string;
  count: number | null;
  want: number;
  op: string | null;
  arg: string | null;
  last: { key: string; ch: string } | null;
};

/* A range for an operator: characters from start to end (end excluded), or whole lines from first
   to last. `start` is where the cursor goes after a y. */
type Range =
  | { kind: 'chars'; start: Pos; end: Pos }
  | { kind: 'lines'; first: number; last: number; start: Pos };

type Register = { text: string; linewise: boolean };

/* A Normal mode command, already read: count, operator, motion (or text object) with the f/t
   character, or an action that is not a motion (i, p, u...). */
type Command = {
  count: number | null;
  op: string | null;
  motion: string | null;
  arg: string | null;
  action: string | null;
};

type Parsed =
  | { status: 'pending' }
  | { status: 'cancel' }
  | { status: 'invalid' }
  | { status: 'done'; command: Command };

/* The contract of the three structures of part 1. */
interface TextBuffer {
  readonly length: number;
  slice(from: number, to: number): string;
  insert(at: number, text: string): void;
  delete(from: number, to: number): void;
}

type BufferKind = 'lines' | 'gap' | 'pieces';

function samePos(a: Pos, b: Pos): boolean {
  return a.row === b.row && a.col === b.col;
}

function before(a: Pos, b: Pos): boolean {
  return a.row < b.row || (a.row === b.row && a.col < b.col);
}

function isBlank(ch: string): boolean {
  return ch === ' ' || ch === '\t';
}

/* ---------- The document ----------
   A part 1 buffer and the line index, changing together. The rest of the editor only talks to it. */

class Doc {
  buffer: TextBuffer;
  index: LineIndex;
  private cache = new Map<number, string>();

  constructor(text: string, readonly P: TestPieces, readonly kind: BufferKind = 'pieces') {
    this.buffer = kind === 'lines' ? new P.LineBuffer(text) : kind === 'gap' ? new P.GapBuffer(text) : new P.PieceTable(text);
    this.index = new P.LineIndex(text);
  }

  get length(): number {
    return this.buffer.length;
  }

  lineCount(): number {
    return this.index.count;
  }

  lineStart(row: number): number {
    return this.index.start(row);
  }

  lineEnd(row: number): number {
    return row + 1 < this.index.count ? this.index.start(row + 1) - 1 : this.buffer.length;
  }

  line(row: number): string {
    let text = this.cache.get(row);
    if (text === undefined) {
      text = this.buffer.slice(this.lineStart(row), this.lineEnd(row));
      this.cache.set(row, text);
    }
    return text;
  }

  lineLength(row: number): number {
    return this.lineEnd(row) - this.lineStart(row);
  }

  offset(p: Pos): number {
    return this.lineStart(p.row) + p.col;
  }

  pos(offset: number): Pos {
    const row = this.index.rowOf(offset);
    return { row, col: offset - this.index.start(row) };
  }

  text(): string {
    return this.buffer.slice(0, this.buffer.length);
  }

  insert(at: number, text: string): void {
    if (!text) return;
    this.buffer.insert(at, text);
    this.index.insert(at, text);
    this.cache.clear();
  }

  delete(from: number, to: number): void {
    if (to <= from) return;
    this.buffer.delete(from, to);
    this.index.delete(from, to);
    this.cache.clear();
  }

  /* Replaces the whole text touching only the middle that changed, as undo needs: the equal start
     and end stay where they are, and the piece table does not lose its history. */
  replaceAll(text: string): void {
    const old = this.text();
    let a = 0;
    while (a < old.length && a < text.length && old[a] === text[a]) a++;
    let b = 0;
    while (b < old.length - a && b < text.length - a && old[old.length - 1 - b] === text[text.length - 1 - b]) b++;
    this.delete(a, old.length - b);
    this.insert(a, text.slice(a, text.length - b));
  }

  firstNonBlank(row: number): number {
    const line = this.line(row);
    let col = 0;
    while (col < line.length && isBlank(line[col])) col++;
    return col;
  }

  isEmptyLine(row: number): boolean {
    return this.lineLength(row) === 0;
  }

  isWhiteLine(row: number): boolean {
    return this.firstNonBlank(row) === this.lineLength(row);
  }
}

/* ---------- Stepping character by character ----------
   Vim's inc() and dec() (misc2.c). The cursor can stop at the position after the last character of
   a line, the "NUL position": that is where Vim finds out the line ended.

   inc(): 0 moved within the line; 2 moved and landed on the NUL position; 1 jumped to the next
   line;
          -1 was already at the end of the file.
   dec(): 0 moved back within the line; 1 moved back to the NUL position of the previous line; -1
   was already
          at the start of the file. */

class Walker {
  row: number;
  col: number;

  constructor(readonly doc: Doc, p: Pos) {
    this.row = p.row;
    this.col = p.col;
  }

  get pos(): Pos {
    return { row: this.row, col: this.col };
  }

  set pos(p: Pos) {
    this.row = p.row;
    this.col = p.col;
  }

  /* The character under the cursor, or '' at the NUL position. */
  char(): string {
    return this.doc.line(this.row)[this.col] ?? '';
  }

  inc(): number {
    const length = this.doc.lineLength(this.row);
    if (this.col < length) {
      this.col++;
      return this.col < length ? 0 : 2;
    }
    if (this.row + 1 < this.doc.lineCount()) {
      this.row++;
      this.col = 0;
      return 1;
    }
    return -1;
  }

  dec(): number {
    if (this.col > 0) {
      this.col--;
      return 0;
    }
    if (this.row > 0) {
      this.row--;
      this.col = this.doc.lineLength(this.row);
      return 1;
    }
    return -1;
  }

  /* Like inc() and dec(), but without stopping at the NUL position of a line that has text. */
  incl(): number {
    let r = this.inc();
    if (r >= 1 && this.col > 0) r = this.inc();
    return r;
  }

  decl(): number {
    let r = this.dec();
    if (r === 1 && this.col > 0) r = this.dec();
    return r;
  }

  /* One to the left or right without leaving the line; false if it could not. */
  left(): boolean {
    if (this.col === 0) return false;
    this.col--;
    return true;
  }

  /* Only blanks before the cursor on the line (Vim's inindent). */
  inIndent(extra = 0): boolean {
    return this.doc.firstNonBlank(this.row) >= this.col + extra;
  }
}

/* The motion of dd, cc and yy, which Vim calls _: `count` lines starting from the cursor's,
   linewise. The cursor goes to the first non-blank of the last one, except with y, which does not
   move it. It comes ready-made: the command reader returns `_` when the operator is typed twice. */
function lineMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  const n = m.count ?? 1;
  const last = doc.lineCount() - 1;
  if (n > 1 && pos.row >= last) return null;
  const row = Math.min(pos.row + n - 1, last);
  const inLine = (col: number) => Math.max(0, Math.min(col, doc.lineLength(row) - 1));
  if (m.op === 'y') return { to: { row, col: n === 1 ? pos.col : inLine(m.want) }, kind: 'linewise', want: m.want, ok: true };
  const col = inLine(doc.firstNonBlank(row));
  return { to: { row, col }, kind: 'linewise', want: col, ok: true };
}

/* ---------- The editor ----------
   The loop: each key comes in through key(), and the pieces decide what it does. */

type Mode = 'normal' | 'insert' | 'command';

type Change = { command: Command; typed: string[] };

/* A key and what the editor knew after it: what the lab shows on the tape. */
type TraceEntry = {
  key: string;
  mode: Mode;
  pending: string;
  range: Range | null;
  beep: boolean;
};

const CURSOR_MOTIONS = ['h', 'l', 'j', 'k', '0', '^', '$', 'gg', 'G'];
const WORD_MOTIONS = ['w', 'W', 'b', 'B', 'e', 'E', 'ge', 'gE'];
const FIND_MOTIONS = ['f', 't', 'F', 'T', ';', ',', '%'];
const INSERT_ACTIONS = ['i', 'a', 'I', 'A', 'o', 'O'];

class Editor {
  doc: Doc;
  cursor: Pos = { row: 0, col: 0 };
  want = 0;
  mode: Mode = 'normal';
  pending: string[] = [];
  register: Register | null = null;
  lastFind: { key: string; ch: string } | null = null;
  finalNewline: boolean;
  history: History;
  lastChange: Change | null = null;
  lastRange: Range | null = null;
  cmdline = '';
  message = '';
  beeped = false;
  modified = false;
  /* The text of the last :w, or the one at opening: going back to it with u or Ctrl-R clears the
     [+], as in Vim. */
  savedText: string;
  trace: TraceEntry[] = [];
  /* Called by :w with the file text; returns an error message or null. */
  onWrite: ((content: string) => string | null) | null = null;
  onQuit: (() => void) | null = null;
  /* The status line messages, like Vim's in English. The page swaps them for those of its language. */
  say = {
    unknown: (line: string) => `E492: Not an editor command: ${line}`,
    written: (lines: number) => `${lines}L written`,
    unsaved: 'E37: No write since last change (add ! to override)',
  };

  private insertRun: {
    command: Command;
    count: number;
    typed: string[];
    before: string;
    cursor: Pos;
    /* The text changed along the way, even if it ends up the same: Vim keeps that change too. */
    touched: boolean;
  } | null = null;

  constructor(content: string, readonly P: TestPieces, kind: BufferKind = 'pieces') {
    const opened = P.openText(content);
    this.doc = new Doc(opened.text, P, kind);
    this.finalNewline = opened.finalNewline;
    this.savedText = opened.text;
    this.history = new P.History();
  }

  /* The file as it would be written. */
  content(): string {
    return this.P.saveText(this.doc.text(), this.finalNewline);
  }

  lines(): string[] {
    const out: string[] = [];
    for (let r = 0; r < this.doc.lineCount(); r++) out.push(this.doc.line(r));
    return out;
  }

  /* A sequence in Vim notation: "d2w", "cwazul<Esc>". */
  send(notation: string): void {
    for (const k of this.P.parseKeys(notation)) this.key(k);
  }

  key(k: string): void {
    this.beeped = false;
    this.lastRange = null;
    if (this.mode === 'insert') this.insertKey(k);
    else if (this.mode === 'command') this.commandKey(k);
    else this.normalKey(k);
    this.trace.push({ key: k, mode: this.mode, pending: this.pending.join(''), range: this.lastRange, beep: this.beeped });
    if (this.trace.length > 500) this.trace.shift();
  }

  private beep(): void {
    this.beeped = true;
  }

  private clampNormal(p: Pos): Pos {
    const row = Math.max(0, Math.min(p.row, this.doc.lineCount() - 1));
    const length = this.doc.lineLength(row);
    return { row, col: Math.max(0, Math.min(p.col, length - 1)) };
  }

  private normalKey(k: string): void {
    this.pending.push(k);
    const parsed = this.P.parseCommand(this.pending);
    if (parsed.status === 'pending') return;
    this.pending = [];
    if (parsed.status === 'invalid') this.beep();
    if (parsed.status !== 'done') return;
    this.run(parsed.command);
  }

  private run(cmd: Command): void {
    const textBefore = this.doc.text();
    const cursorBefore = this.cursor;

    if (cmd.action) {
      this.action(cmd, textBefore, cursorBefore);
      return;
    }
    if (!cmd.op) {
      const m = this.motion(cmd);
      if (!m) return;
      this.cursor = this.clampNormal(m.to);
      this.want = m.want;
      return;
    }

    // Where the change starts, which u returns to: the lesser of the cursor and the end of the motion.
    let saved: Pos;
    let range: Range | null;
    if (isTextObject(cmd.motion!)) {
      const object = this.P.textObject(this.doc, this.cursor, cmd.motion!, cmd.count ?? 1);
      if (!object?.ok) {
        // Without an object, the cursor stays where the search stopped, and its column becomes the
        // desired one.
        if (object) this.cursor = this.clampNormal(object.to);
        this.want = this.cursor.col;
        return this.beep();
      }
      saved = before(object.to, object.start) ? object.to : object.start;
      // The operator works from the start of the object, even an empty one: ci( in f() types
      // between the parentheses, wherever the cursor is.
      this.cursor = object.start;
      range = this.P.operatorRange(this.doc, object.start, { to: object.to, kind: object.kind, want: this.want, ok: true }, cmd.op);
    } else {
      const m = this.motion(cmd);
      if (!m) return;
      saved = before(m.to, this.cursor) ? m.to : this.cursor;
      range = this.P.operatorRange(this.doc, this.cursor, m, cmd.op);
    }
    if (!range) {
      // Empty region (dh at column 0): d does not change the text, but leaves a step in undo, as in
      // Vim; y stores the empty text and c only enters Insert mode.
      if (cmd.op === 'y') this.register = { text: '', linewise: false };
      if (cmd.op === 'd') this.changed(cmd, [], textBefore, saved, true);
      if (cmd.op === 'c') {
        this.mode = 'insert';
        this.insertRun = { command: cmd, count: 1, typed: [], before: textBefore, cursor: saved, touched: true };
      }
      return;
    }
    this.lastRange = range;
    // A multi-line cc first deletes the lines below, with the cursor on the second: that is where
    // Vim starts remembering the change from.
    if (cmd.op === 'c' && range.kind === 'lines' && range.last > range.first) saved = { row: saved.row + 1, col: saved.col };

    const result = this.P.applyOperator(this.doc, cmd.op, range);
    if (result.register) this.register = result.register;
    this.cursor = result.cursor;
    if (cmd.op === 'c') {
      this.mode = 'insert';
      this.insertRun = { command: cmd, count: 1, typed: [], before: textBefore, cursor: saved, touched: true };
      return;
    }
    this.cursor = this.clampNormal(this.cursor);
    this.want = this.cursor.col;
    if (cmd.op !== 'y') this.changed(cmd, [], textBefore, saved, result.register !== null);
  }

  /* Calls the motion piece. A motion that fails beeps, and the cursor stays where it stopped. */
  private motion(cmd: Command): Motion | null {
    const key = cmd.motion!;
    const ctx: MotionContext = { key, count: cmd.count, want: this.want, op: cmd.op, arg: cmd.arg, last: this.lastFind };
    let m: Motion | null;
    if (key === '_') m = lineMotion(this.doc, this.cursor, ctx);
    else if (CURSOR_MOTIONS.includes(key)) m = this.P.cursorMotion(this.doc, this.cursor, ctx);
    else if (WORD_MOTIONS.includes(key)) m = this.P.wordMotion(this.doc, this.cursor, ctx);
    else if (FIND_MOTIONS.includes(key)) {
      if ('fFtT'.includes(key) && cmd.arg) this.lastFind = { key, ch: cmd.arg };
      m = this.P.findMotion(this.doc, this.cursor, ctx);
    } else m = null;
    if (!m) {
      this.beep();
      return null;
    }
    if (!m.ok) {
      this.beep();
      this.cursor = this.clampNormal(m.to);
      return null;
    }
    return m;
  }

  private action(cmd: Command, textBefore: string, cursorBefore: Pos): void {
    const a = cmd.action!;
    const count = cmd.count ?? 1;
    if (INSERT_ACTIONS.includes(a)) {
      this.cursor = this.P.startInsert(this.doc, this.cursor, a);
      this.mode = 'insert';
      // o and O keep the line they left from; the others, the place where the text will go in.
      const saved = a === 'o' || a === 'O' ? cursorBefore : this.cursor;
      this.insertRun = { command: cmd, count, typed: [], before: textBefore, cursor: saved, touched: false };
      return;
    }
    switch (a) {
      case 'p':
      case 'P':
        if (!this.register) return this.beep();
        this.cursor = this.P.put(this.doc, this.cursor, this.register, a === 'P', count);
        this.want = this.cursor.col;
        this.changed(cmd, [], textBefore, cursorBefore);
        return;
      case 'u':
      case '<C-r>':
        for (let i = 0; i < count; i++) {
          const edit = a === 'u' ? this.history.undo() : this.history.redo();
          if (!edit) return this.beep();
          const from = this.lines();
          this.doc.replaceAll(a === 'u' ? edit.before : edit.after);
          this.cursor = this.clampNormal(undoCursor(from, this.lines(), edit.cursor, this.cursor));
          this.want = this.cursor.col;
          this.modified = this.doc.text() !== this.savedText;
        }
        return;
      case '.':
        if (!this.lastChange) return this.beep();
        // If the command fails (ci" on a line without quotes), what was typed after it does not
        // count: the remaining keys would be read as commands. The last change stays as it was.
        for (const k of this.P.dotKeys(this.lastChange, cmd.count)) {
          this.key(k);
          if (this.beeped) return;
        }
        return;
      case ':':
        this.mode = 'command';
        this.cmdline = '';
        this.message = '';
        return;
    }
  }

  /* A complete change: goes into the undo history and becomes the dot's last change. */
  private changed(cmd: Command, typed: string[], textBefore: string, cursorBefore: Pos, always = false): void {
    const after = this.doc.text();
    if (always || after !== textBefore) {
      this.history.push({ before: textBefore, after, cursor: cursorBefore });
      this.modified = true;
    }
    if (this.P.isChange(cmd)) this.lastChange = { command: cmd, typed };
  }

  private insertKey(k: string): void {
    const run = this.insertRun!;
    if (k !== '<Esc>') {
      run.typed.push(k);
      const length = this.doc.length;
      this.cursor = this.P.insertKey(this.doc, this.cursor, k);
      if (this.doc.length !== length) run.touched = true;
      return;
    }
    // The 3 of "3ia<Esc>": the typed text goes in two more times.
    for (let i = 1; i < run.count; i++) {
      if (run.command.action === 'o' || run.command.action === 'O') {
        this.cursor = this.P.startInsert(this.doc, this.cursor, run.command.action);
      }
      for (const typed of run.typed) this.cursor = this.P.insertKey(this.doc, this.cursor, typed);
    }
    this.cursor = this.P.leaveInsert(this.doc, this.cursor);
    this.want = this.cursor.col;
    this.mode = 'normal';
    this.insertRun = null;
    this.changed(run.command, [...run.typed, '<Esc>'], run.before, run.cursor, run.touched);
  }

  private commandKey(k: string): void {
    if (k === '<Esc>' || (k === '<BS>' && this.cmdline === '')) {
      this.mode = 'normal';
      return;
    }
    if (k === '<BS>') {
      this.cmdline = this.cmdline.slice(0, -1);
      return;
    }
    if (k !== '<CR>') {
      if (k.length === 1) this.cmdline += k;
      return;
    }
    this.mode = 'normal';
    const line = this.cmdline.trim();
    const write = line === 'w' || line === 'wq' || line === 'x';
    const quit = line === 'q' || line === 'q!' || line === 'wq' || line === 'x';
    if (!write && !quit) {
      this.message = this.say.unknown(line);
      return this.beep();
    }
    if (write) {
      const error = this.onWrite ? this.onWrite(this.content()) : null;
      if (error) {
        this.message = error;
        return this.beep();
      }
      this.modified = false;
      this.savedText = this.doc.text();
      this.message = this.say.written(this.doc.lineCount());
    }
    if (quit) {
      if (line === 'q' && this.modified) {
        this.message = this.say.unsaved;
        return this.beep();
      }
      this.onQuit?.();
    }
  }
}

/* Where Vim puts the cursor after u and Ctrl-R (u_undoredo, in undo.c). `from` is the text before
   the step, `to` the text after, `saved` where the cursor was when the change began. */
function undoCursor(from: string[], to: string[], saved: Pos, cursor: Pos): Pos {
  let top = 0;
  while (top < from.length && top < to.length && from[top] === to[top]) top++;
  let tail = 0;
  while (tail < from.length - top && tail < to.length - top && from[from.length - 1 - tail] === to[to.length - 1 - tail]) tail++;
  // Equal lines make the change ambiguous ("a", "a" becoming "a"): it moves up to near the saved
  // cursor, where Vim recorded it.
  const removed = from.length - top - tail;
  const added = to.length - top - tail;
  const block = removed > 0 ? from : to;
  const size = removed + added;
  while ((removed === 0 || added === 0) && size > 0 && top > saved.row + 1 && block[top - 1] === block[top + size - 1]) {
    top--;
    tail++;
  }
  // A change that changed nothing (x on an empty line) returns the cursor to where it was.
  if (removed === 0 && added === 0) return saved;

  // If the saved cursor falls in the replaced passage (or on the line right before or after it), it
  // goes back there; otherwise the cursor goes to the first replaced line.
  let row: number;
  let col = cursor.col;
  if (saved.row >= top - 1 && saved.row <= top + added) {
    row = saved.row;
    col = saved.col;
  } else {
    row = top;
  }
  row = Math.min(row, to.length - 1);
  // A difference of only one line is the case of o: the cursor goes back to the line it left from.
  if (saved.row + 1 === row && row > 0) row--;
  if (saved.row === row) return { row, col: saved.col };
  const line = to[row];
  col = 0;
  while (col < line.length - 1 && isBlank(line[col])) col++;
  return { row, col };
}

function isTextObject(motion: string): boolean {
  return motion.length === 2 && (motion[0] === 'i' || motion[0] === 'a');
}
