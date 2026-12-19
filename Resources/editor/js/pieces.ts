/* As peças de referência do editor de bolso. Cada trecho entre dois marcadores "Checkpoint N" é a
   solução de um checkpoint, e o app mostra só aquele trecho. Os comentários dentro dos trechos vão
   em pares en/pt: o app deixa só o do idioma do aluno. */

/* ---------- Checkpoint 1 ---------- */

// en: The file keeps its final newline apart: the lines are what sits between the newlines.
// pt: O arquivo guarda à parte a quebra de linha final: as linhas são o que fica entre as quebras.
function openText(content: string): { text: string; finalNewline: boolean } {
  if (content.endsWith('\n')) return { text: content.slice(0, -1), finalNewline: true };
  return { text: content, finalNewline: false };
}

function saveText(text: string, finalNewline: boolean): string {
  return finalNewline ? text + '\n' : text;
}

class LineBuffer {
  lines: string[];

  constructor(text: string) {
    this.lines = text.split('\n');
  }

  // en: Every line but the last is followed by a newline.
  // pt: Toda linha menos a última vem seguida de uma quebra.
  get length(): number {
    let total = this.lines.length - 1;
    for (const line of this.lines) total += line.length;
    return total;
  }

  // en: Which line a position falls in, and how far into it.
  // pt: Em que linha cai uma posição, e quanto dentro dela.
  locate(at: number): { row: number; col: number } {
    let row = 0;
    while (row < this.lines.length - 1 && at > this.lines[row].length) {
      at -= this.lines[row].length + 1;
      row++;
    }
    return { row, col: at };
  }

  slice(from: number, to: number): string {
    const a = this.locate(from);
    const b = this.locate(to);
    if (a.row === b.row) return this.lines[a.row].slice(a.col, b.col);
    const parts = [this.lines[a.row].slice(a.col)];
    for (let row = a.row + 1; row < b.row; row++) parts.push(this.lines[row]);
    parts.push(this.lines[b.row].slice(0, b.col));
    return parts.join('\n');
  }

  insert(at: number, text: string): void {
    const { row, col } = this.locate(at);
    const line = this.lines[row];
    this.lines.splice(row, 1, ...(line.slice(0, col) + text + line.slice(col)).split('\n'));
  }

  delete(from: number, to: number): void {
    const a = this.locate(from);
    const b = this.locate(to);
    this.lines.splice(a.row, b.row - a.row + 1, this.lines[a.row].slice(0, a.col) + this.lines[b.row].slice(b.col));
  }
}

/* ---------- Checkpoint 2 ---------- */

class GapBuffer {
  chars: string[];
  gapStart: number;
  gapEnd: number;

  // en: The text, then an empty gap where the next insertions go.
  // pt: O texto, e depois um buraco vazio onde entram as próximas inserções.
  constructor(text: string, capacity = 16) {
    this.chars = text.split('').concat(new Array(capacity).fill(''));
    this.gapStart = text.length;
    this.gapEnd = text.length + capacity;
  }

  get length(): number {
    return this.chars.length - (this.gapEnd - this.gapStart);
  }

  // en: Moving the gap copies the characters that are in the way to its other side.
  // pt: Mover o buraco copia os caracteres que estão no caminho para o outro lado dele.
  moveGap(at: number): void {
    while (this.gapStart > at) {
      this.gapStart--;
      this.gapEnd--;
      this.chars[this.gapEnd] = this.chars[this.gapStart];
      this.chars[this.gapStart] = '';
    }
    while (this.gapStart < at) {
      this.chars[this.gapStart] = this.chars[this.gapEnd];
      this.chars[this.gapEnd] = '';
      this.gapStart++;
      this.gapEnd++;
    }
  }

  insert(at: number, text: string): void {
    this.moveGap(at);
    if (this.gapEnd - this.gapStart < text.length) {
      // en: A full gap doubles the array: amortized, each character is copied a constant number of times.
      // pt: Um buraco cheio dobra o array: na média, cada caractere é copiado um número fixo de vezes.
      const extra = Math.max(text.length, this.chars.length);
      this.chars = this.chars.slice(0, this.gapEnd).concat(new Array(extra).fill(''), this.chars.slice(this.gapEnd));
      this.gapEnd += extra;
    }
    for (const ch of text.split('')) this.chars[this.gapStart++] = ch;
  }

  delete(from: number, to: number): void {
    this.moveGap(from);
    for (let i = this.gapEnd; i < this.gapEnd + (to - from); i++) this.chars[i] = '';
    this.gapEnd += to - from;
  }

  slice(from: number, to: number): string {
    const gap = this.gapEnd - this.gapStart;
    let out = '';
    for (let i = from; i < to; i++) out += this.chars[i < this.gapStart ? i : i + gap];
    return out;
  }
}

/* ---------- Checkpoint 3 ---------- */

type Piece = { source: 'original' | 'added'; start: number; length: number };

class PieceTable {
  original: string;
  added = '';
  pieces: Piece[];

  constructor(text: string) {
    this.original = text;
    this.pieces = text.length > 0 ? [{ source: 'original', start: 0, length: text.length }] : [];
  }

  get length(): number {
    let total = 0;
    for (const piece of this.pieces) total += piece.length;
    return total;
  }

  insert(at: number, text: string): void {
    if (text.length === 0) return;
    const start = this.added.length;
    this.added += text;
    let i = 0;
    while (i < this.pieces.length && at > this.pieces[i].length) {
      at -= this.pieces[i].length;
      i++;
    }
    const fresh: Piece = { source: 'added', start, length: text.length };
    const piece = this.pieces[i];
    if (!piece) {
      this.pieces.push(fresh);
    } else if (at === 0) {
      this.pieces.splice(i, 0, fresh);
    } else if (at === piece.length) {
      // en: Typing in a row only grows the last piece.
      // pt: Digitar em sequência só aumenta o último pedaço.
      if (piece.source === 'added' && piece.start + piece.length === start) piece.length += text.length;
      else this.pieces.splice(i + 1, 0, fresh);
    } else {
      this.pieces.splice(i, 1,
        { source: piece.source, start: piece.start, length: at },
        fresh,
        { source: piece.source, start: piece.start + at, length: piece.length - at });
    }
  }

  delete(from: number, to: number): void {
    const kept: Piece[] = [];
    let pos = 0;
    for (const piece of this.pieces) {
      const a = pos;
      const b = pos + piece.length;
      pos = b;
      if (b <= from || a >= to) {
        kept.push(piece);
        continue;
      }
      // en: A piece cut by the deletion keeps what is outside it, on one side or both.
      // pt: Um pedaço cortado pela remoção fica com o que está fora dela, de um lado ou dos dois.
      if (a < from) kept.push({ source: piece.source, start: piece.start, length: from - a });
      if (b > to) kept.push({ source: piece.source, start: piece.start + (to - a), length: b - to });
    }
    this.pieces = kept;
  }

  slice(from: number, to: number): string {
    let out = '';
    let pos = 0;
    for (const piece of this.pieces) {
      const a = Math.max(from, pos);
      const b = Math.min(to, pos + piece.length);
      if (a < b) {
        const text = piece.source === 'original' ? this.original : this.added;
        out += text.slice(piece.start + (a - pos), piece.start + (b - pos));
      }
      pos += piece.length;
      if (pos >= to) break;
    }
    return out;
  }
}

/* ---------- Checkpoint 4 ---------- */

class LineIndex {
  // en: Where each line starts. The first one always starts at 0.
  // pt: Onde cada linha começa. A primeira sempre começa em 0.
  starts: number[] = [0];

  constructor(text: string) {
    for (let i = 0; i < text.length; i++) if (text[i] === '\n') this.starts.push(i + 1);
  }

  get count(): number {
    return this.starts.length;
  }

  start(row: number): number {
    return this.starts[row];
  }

  // en: Binary search: the last line that starts at or before the offset.
  // pt: Busca binária: a última linha que começa na posição ou antes dela.
  rowOf(offset: number): number {
    let lo = 0;
    let hi = this.starts.length - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (this.starts[mid] <= offset) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  insert(at: number, text: string): void {
    const row = this.rowOf(at);
    const added: number[] = [];
    for (let i = 0; i < text.length; i++) if (text[i] === '\n') added.push(at + i + 1);
    for (let r = row + 1; r < this.starts.length; r++) this.starts[r] += text.length;
    this.starts.splice(row + 1, 0, ...added);
  }

  delete(from: number, to: number): void {
    // en: A line whose start falls in (from, to] lost the newline before it.
    // pt: Uma linha que começa em (from, to] perdeu a quebra que vinha antes dela.
    const first = this.rowOf(from) + 1;
    let last = first;
    while (last < this.starts.length && this.starts[last] <= to) last++;
    this.starts.splice(first, last - first);
    for (let r = first; r < this.starts.length; r++) this.starts[r] -= to - from;
  }
}

/* ---------- Checkpoint 5 ---------- */

const NAMED_KEYS: Record<string, string> = {
  Escape: '<Esc>',
  Enter: '<CR>',
  Backspace: '<BS>',
  Tab: '<Tab>',
  Delete: '<Del>',
  ArrowLeft: '<Left>',
  ArrowRight: '<Right>',
  ArrowUp: '<Up>',
  ArrowDown: '<Down>',
};

function keyName(e: { key: string; ctrlKey: boolean; altKey: boolean; metaKey: boolean }): string | null {
  // en: Command-key shortcuts belong to the app, and a dead key waits for the letter after it.
  // pt: Os atalhos com Command são do app, e uma tecla morta espera a letra seguinte.
  if (e.metaKey || e.key === 'Dead') return null;
  if (e.ctrlKey) {
    if (e.key === '[') return '<Esc>';
    return e.key.length === 1 ? `<C-${e.key.toLowerCase()}>` : null;
  }
  if (e.key in NAMED_KEYS) return NAMED_KEYS[e.key];
  return e.key.length === 1 ? e.key : null;
}

const NOTATION: Record<string, string> = {
  esc: '<Esc>', cr: '<CR>', enter: '<CR>', bs: '<BS>', tab: '<Tab>', del: '<Del>', lt: '<',
  left: '<Left>', right: '<Right>', up: '<Up>', down: '<Down>',
};

function parseKeys(notation: string): string[] {
  const keys: string[] = [];
  let i = 0;
  while (i < notation.length) {
    if (notation[i] === '<') {
      const close = notation.indexOf('>', i);
      const name = close > i ? notation.slice(i + 1, close).toLowerCase() : '';
      const control = /^c-(.)$/.exec(name);
      if (name in NOTATION || control) {
        keys.push(control ? `<C-${control[1]}>` : NOTATION[name]);
        i = close + 1;
        continue;
      }
    }
    // en: A < that does not start a name is the key itself.
    // pt: Um < que não começa um nome é a própria tecla.
    keys.push(notation[i]);
    i++;
  }
  return keys;
}

/* ---------- Checkpoint 6 ---------- */

// en: The column the cursor lands on in a line: the wanted one, or the last character.
// pt: A coluna em que o cursor cai numa linha: a desejada, ou o último caractere.
function columnFor(doc: Doc, row: number, want: number): number {
  return Math.max(0, Math.min(want, doc.lineLength(row) - 1));
}

// en: The first non-blank, or the last character of a line that only has blanks.
// pt: O primeiro não branco, ou o último caractere de uma linha só de brancos.
function firstNonBlankFixed(doc: Doc, row: number): number {
  return Math.max(0, Math.min(doc.firstNonBlank(row), doc.lineLength(row) - 1));
}

function cursorMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  const n = m.count ?? 1;
  const last = doc.lineCount() - 1;
  const length = doc.lineLength(pos.row);
  const at = (row: number, col: number, kind: Kind, want = col): Motion => ({ to: { row, col }, kind, want, ok: true });

  switch (m.key) {
    case 'h': {
      const col = Math.max(0, pos.col - n);
      // en: Not moving at all is a failure, unless an operator waits (dh in column 0 does nothing).
      // pt: Não andar nada é falha, a não ser que um operador espere (dh na coluna 0 não faz nada).
      if (col === pos.col && !m.op) return null;
      return at(pos.row, col, 'exclusive');
    }
    case 'l': {
      let col = pos.col;
      let kind: Kind = 'exclusive';
      for (let i = 0; i < n; i++) {
        if (col + 1 < length) {
          col++;
        } else {
          // en: At the last character, an operator still takes it: dl deletes it.
          // pt: No último caractere, um operador ainda o pega: dl o apaga.
          if (m.op && length > 0) kind = 'inclusive';
          break;
        }
      }
      if (col === pos.col && !m.op) return null;
      return at(pos.row, col, kind);
    }
    case 'j':
    case 'k': {
      if (m.key === 'j' ? pos.row >= last : pos.row <= 0) return null;
      const row = m.key === 'j' ? Math.min(pos.row + n, last) : Math.max(pos.row - n, 0);
      return at(row, columnFor(doc, row, m.want), 'linewise', m.want);
    }
    case '_': {
      if (n > 1 && pos.row >= last) return null;
      const row = Math.min(pos.row + n - 1, last);
      // en: Like Vim, the line goes to its first non-blank, except for y, which leaves the cursor alone.
      // pt: Como no Vim, a linha vai para o primeiro não branco, menos no y, que não mexe no cursor.
      if (m.op === 'y') return at(row, n === 1 ? pos.col : columnFor(doc, row, m.want), 'linewise', m.want);
      return at(row, firstNonBlankFixed(doc, row), 'linewise');
    }
    case '0':
      return at(pos.row, 0, 'exclusive');
    case '^':
      return at(pos.row, firstNonBlankFixed(doc, pos.row), 'exclusive');
    case '$': {
      if (n > 1 && pos.row >= last) return null;
      const row = Math.min(pos.row + n - 1, last);
      return at(row, Math.max(0, doc.lineLength(row) - 1), 'inclusive', Infinity);
    }
    case 'gg':
    case 'G': {
      const row = m.count !== null ? Math.min(Math.max(m.count, 1), last + 1) - 1 : m.key === 'G' ? last : 0;
      return at(row, firstNonBlankFixed(doc, row), 'linewise');
    }
  }
  return null;
}

/* ---------- Checkpoint 7 ---------- */

function startInsert(doc: Doc, cursor: Pos, key: string): Pos {
  const length = doc.lineLength(cursor.row);
  switch (key) {
    case 'a':
      return { row: cursor.row, col: length === 0 ? 0 : cursor.col + 1 };
    case 'I':
      return { row: cursor.row, col: doc.firstNonBlank(cursor.row) };
    case 'A':
      return { row: cursor.row, col: length };
    case 'o':
      doc.insert(doc.lineEnd(cursor.row), '\n');
      return { row: cursor.row + 1, col: 0 };
    case 'O':
      doc.insert(doc.lineStart(cursor.row), '\n');
      return { row: cursor.row, col: 0 };
  }
  return cursor;
}

function insertKey(doc: Doc, cursor: Pos, key: string): Pos {
  const at = doc.offset(cursor);
  if (key === '<CR>') {
    doc.insert(at, '\n');
    return { row: cursor.row + 1, col: 0 };
  }
  if (key === '<BS>') {
    if (at === 0) return cursor;
    // en: In column 0 the character before is the newline: the two lines become one.
    // pt: Na coluna 0 o caractere de antes é a quebra: as duas linhas viram uma.
    const back = doc.pos(at - 1);
    doc.delete(at - 1, at);
    return back;
  }
  const ch = key === '<Tab>' ? '\t' : key;
  if (ch.length !== 1) return cursor;
  doc.insert(at, ch);
  return { row: cursor.row, col: cursor.col + 1 };
}

// en: In Insert mode the cursor sits between characters; in Normal mode, on one.
// pt: No modo Inserção o cursor fica entre caracteres; no Normal, sobre um.
function leaveInsert(doc: Doc, cursor: Pos): Pos {
  return { row: cursor.row, col: Math.max(0, cursor.col - 1) };
}

/* ---------- Checkpoint 8 ---------- */

type View = { top: number; left: number; width: number; height: number };
type Screen = { view: View; rows: string[]; cursor: Pos };

const TAB_WIDTH = 4;

// en: A tab takes the screen up to the next multiple of 4.
// pt: Uma tabulação ocupa a tela até o próximo múltiplo de 4.
function screenColumn(line: string, col: number): number {
  let x = 0;
  for (let i = 0; i < col && i < line.length; i++) x = line[i] === '\t' ? x + TAB_WIDTH - (x % TAB_WIDTH) : x + 1;
  return x + Math.max(0, col - line.length);
}

function layoutScreen(doc: Doc, view: View, cursor: Pos): Screen {
  let { top, left } = view;
  const x = screenColumn(doc.line(cursor.row), cursor.col);
  // en: Scroll only as much as it takes for the cursor to fit.
  // pt: Rolar só o necessário para o cursor caber.
  if (cursor.row < top) top = cursor.row;
  if (cursor.row >= top + view.height) top = cursor.row - view.height + 1;
  if (x < left) left = x;
  if (x >= left + view.width) left = x - view.width + 1;
  const rows: string[] = [];
  for (let r = top; r < top + view.height; r++) {
    if (r >= doc.lineCount()) {
      rows.push('~');
      continue;
    }
    const line = doc.line(r);
    let expanded = '';
    for (const ch of line) expanded += ch === '\t' ? ' '.repeat(TAB_WIDTH - (expanded.length % TAB_WIDTH)) : ch;
    rows.push(expanded.slice(left, left + view.width));
  }
  return { view: { top, left, width: view.width, height: view.height }, rows, cursor: { row: cursor.row - top, col: x - left } };
}

/* ---------- Checkpoint 9 ---------- */

// en: 0 blank, 1 punctuation, 2 word (letters, digits, _ and accented letters). For W, B and E
// en: there are only blanks and the rest.
// pt: 0 branco, 1 pontuação, 2 palavra (letras, dígitos, _ e letras acentuadas). Para W, B e E só
// pt: há brancos e o resto.
function charClass(ch: string, big: boolean): number {
  if (ch === '' || ch === ' ' || ch === '\t' || ch === '\u00a0') return 0;
  if (big) return 1;
  const c = ch.charCodeAt(0);
  if ((c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c === 95 || c >= 0xc0) return 2;
  return 1;
}

// en: Vim's fwd_word. With eol (an operator waits), the last word stops at the end of its line.
// pt: O fwd_word do Vim. Com eol (um operador espera), a última palavra para no fim da linha dela.
function forwardWord(w: Walker, count: number, big: boolean, eol: boolean): boolean {
  const cls = () => charClass(w.char(), big);
  while (count-- > 0) {
    const start = cls();
    const lastLine = w.row === w.doc.lineCount() - 1;
    let i = w.inc();
    if (i === -1 || (i >= 1 && lastLine)) return false;
    if (i >= 1 && eol && count === 0) return true;
    if (start !== 0) {
      while (cls() === start) {
        i = w.inc();
        if (i === -1 || (i >= 1 && eol && count === 0)) return true;
      }
    }
    while (cls() === 0) {
      // en: An empty line counts as a word.
      // pt: Uma linha vazia conta como palavra.
      if (w.col === 0 && w.doc.isEmptyLine(w.row)) break;
      i = w.inc();
      if (i === -1 || (i >= 1 && eol && count === 0)) return true;
    }
  }
  return true;
}

// en: Vim's bck_word.
// pt: O bck_word do Vim.
function backWord(w: Walker, count: number, big: boolean, stop: boolean): boolean {
  const cls = () => charClass(w.char(), big);
  while (count-- > 0) {
    const start = cls();
    if (w.dec() === -1) return false;
    let emptyLine = false;
    if (!stop || start === cls() || start === 0) {
      while (cls() === 0) {
        if (w.col === 0 && w.doc.isEmptyLine(w.row)) {
          emptyLine = true;
          break;
        }
        if (w.dec() === -1) return true;
      }
      if (!emptyLine) {
        const c = cls();
        while (cls() === c) if (w.dec() === -1) return true;
      }
    }
    // en: One step too far: back onto the first character of the word.
    // pt: Um passo a mais: volta para o primeiro caractere da palavra.
    if (!emptyLine) w.inc();
    stop = false;
  }
  return true;
}

// en: Vim's end_word. With stop, a cursor already at the end of a word stays there (what cw uses).
// pt: O end_word do Vim. Com stop, um cursor que já está no fim de uma palavra fica (é o que o cw usa).
function endWord(w: Walker, count: number, big: boolean, stop: boolean, empty: boolean): boolean {
  const cls = () => charClass(w.char(), big);
  while (count-- > 0) {
    const start = cls();
    if (w.inc() === -1) return false;
    let emptyLine = false;
    if (cls() === start && start !== 0) {
      while (cls() === start) if (w.inc() === -1) return false;
    } else if (!stop || start === 0) {
      while (cls() === 0) {
        if (w.col === 0 && w.doc.isEmptyLine(w.row) && empty) {
          emptyLine = true;
          break;
        }
        if (w.inc() === -1) return false;
      }
      if (!emptyLine) {
        const c = cls();
        while (cls() === c) if (w.inc() === -1) return false;
      }
    }
    if (!emptyLine) w.dec();
    stop = false;
  }
  return true;
}

// en: Vim's bckend_word, for ge.
// pt: O bckend_word do Vim, para o ge.
function backEndWord(w: Walker, count: number, big: boolean, eol: boolean): boolean {
  const cls = () => charClass(w.char(), big);
  while (count-- > 0) {
    const start = cls();
    let i = w.dec();
    if (i === -1) return false;
    if (eol && i === 1) return true;
    if (start !== 0) {
      while (cls() === start) {
        i = w.dec();
        if (i === -1 || (eol && i === 1)) return true;
      }
    }
    while (cls() === 0) {
      if (w.col === 0 && w.doc.isEmptyLine(w.row)) break;
      i = w.dec();
      if (i === -1 || (eol && i === 1)) return true;
    }
  }
  return true;
}

function wordMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  const big = m.key === 'W' || m.key === 'B' || m.key === 'E' || m.key === 'gE';
  const n = m.count ?? 1;
  const w = new Walker(doc, pos);
  switch (m.key) {
    case 'w':
    case 'W':
    case 'e':
    case 'E': {
      let toEnd = m.key === 'e' || m.key === 'E';
      let kind: Kind = toEnd ? 'inclusive' : 'exclusive';
      let stay = false;
      // en: cw on a word is ce, and stays in the word when the cursor is on its last character.
      // pt: cw numa palavra é ce, e fica na palavra quando o cursor está no último caractere dela.
      if (!toEnd && m.op === 'c' && w.char() !== '' && !isBlank(w.char())) {
        toEnd = true;
        kind = 'inclusive';
        stay = true;
      }
      const ok = toEnd ? endWord(w, n, big, stay, false) : forwardWord(w, n, big, m.op !== null);
      // en: The cursor does not stay on the end of a line it moved to: back one, inclusive.
      // pt: O cursor não fica no fim da linha para onde andou: volta um, inclusivo.
      if (before(pos, w.pos) && w.col > 0 && w.char() === '') {
        w.col--;
        kind = 'inclusive';
      }
      return { to: w.pos, kind, want: w.col, ok: ok || m.op !== null };
    }
    case 'b':
    case 'B': {
      const ok = backWord(w, n, big, false);
      return { to: w.pos, kind: 'exclusive', want: w.col, ok };
    }
    case 'ge':
    case 'gE': {
      const ok = backEndWord(w, n, big, false);
      return { to: w.pos, kind: 'inclusive', want: w.col, ok };
    }
  }
  return null;
}

/* ---------- Checkpoint 10 ---------- */

const OPPOSITE_FIND: Record<string, string> = { f: 'F', F: 'f', t: 'T', T: 't' };

function findMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  if (m.key === '%') return m.count !== null ? percentLine(doc, m.count) : matchPair(doc, pos);
  const n = m.count ?? 1;
  let key: string;
  let ch: string;
  let stop = true;
  if (m.key === ';' || m.key === ',') {
    if (!m.last) return null;
    key = m.key === ',' ? OPPOSITE_FIND[m.last.key] : m.last.key;
    ch = m.last.ch;
    // en: ; after t must move: skip the target right next to the cursor.
    // pt: ; depois de t precisa andar: pula o alvo colado no cursor.
    if ((key === 't' || key === 'T') && n === 1) stop = false;
  } else {
    key = m.key;
    ch = m.arg ?? '';
  }
  const forward = key === 'f' || key === 't';
  const line = doc.line(pos.row);
  let col = pos.col;
  for (let k = 0; k < n; k++) {
    for (;;) {
      if (forward) {
        col++;
        if (col >= line.length) return null;
      } else {
        if (col === 0) return null;
        col--;
      }
      if (line[col] === ch && stop) break;
      stop = true;
    }
  }
  if (key === 't' || key === 'T') col += forward ? -1 : 1;
  return { to: { row: pos.row, col }, kind: forward ? 'inclusive' : 'exclusive', want: col, ok: true };
}

const PAIRS = '()[]{}';

// en: % finds the first bracket from the cursor on, then walks to its pair counting the nesting.
// pt: O % acha o primeiro parêntese a partir do cursor e anda até o par dele contando o aninhamento.
function matchPair(doc: Doc, pos: Pos): Motion | null {
  const line = doc.line(pos.row);
  let col = pos.col;
  while (col < line.length && !PAIRS.includes(line[col])) col++;
  if (col >= line.length) return null;
  const ch = line[col];
  const opens = PAIRS.indexOf(ch) % 2 === 0;
  const other = PAIRS[PAIRS.indexOf(ch) + (opens ? 1 : -1)];
  const w = new Walker(doc, { row: pos.row, col });
  let depth = 0;
  for (;;) {
    if ((opens ? w.inc() : w.dec()) === -1) return null;
    const c = w.char();
    if (c === ch) depth++;
    else if (c === other) {
      if (depth === 0) break;
      depth--;
    }
  }
  return { to: w.pos, kind: 'inclusive', want: w.col, ok: true };
}

// en: With a count, % goes to that percentage of the file.
// pt: Com contagem, o % vai para aquela porcentagem do arquivo.
function percentLine(doc: Doc, count: number): Motion | null {
  if (count > 100) return null;
  const row = Math.max(0, Math.floor((count * doc.lineCount() + 99) / 100) - 1);
  const col = Math.max(0, Math.min(doc.firstNonBlank(row), doc.lineLength(row) - 1));
  return { to: { row, col }, kind: 'linewise', want: col, ok: true };
}

/* ---------- Checkpoint 11 ---------- */

const OPERATORS = ['d', 'c', 'y'];
const MOTION_KEYS = ['h', 'j', 'k', 'l', '0', '^', '$', 'G', 'w', 'W', 'b', 'B', 'e', 'E', ';', ',', '%'];
const CHAR_MOTIONS = ['f', 't', 'F', 'T'];
const ACTIONS = ['i', 'a', 'I', 'A', 'o', 'O', 'p', 'P', 'u', '<C-r>', '.', ':'];
// en: Shortcuts that are an operator and a motion: x is dl, D is d$, Y is yy.
// pt: Atalhos que são um operador e um movimento: x é dl, D é d$, Y é yy.
const SHORTCUTS: Record<string, [string, string]> = {
  x: ['d', 'l'], X: ['d', 'h'], D: ['d', '$'], C: ['c', '$'], s: ['c', 'l'], S: ['c', '_'], Y: ['y', '_'],
};
const OBJECTS: Record<string, string> = {
  w: 'w', W: 'W', p: 'p', '"': '"', "'": "'", '`': '`',
  '(': '(', ')': '(', b: '(', '[': '[', ']': '[', '{': '{', '}': '{', B: '{', '<': '<', '>': '<',
};

function parseCommand(keys: string[]): Parsed {
  if (keys.includes('<Esc>')) return { status: 'cancel' };
  let i = 0;
  // en: A count is digits, but a 0 that does not continue one is the motion 0.
  // pt: Uma contagem são dígitos, mas um 0 que não continua uma é o movimento 0.
  const readCount = (): number | null => {
    let n: number | null = null;
    while (i < keys.length && /^[0-9]$/.test(keys[i]) && (keys[i] !== '0' || n !== null)) {
      n = (n ?? 0) * 10 + Number(keys[i]);
      i++;
    }
    return n;
  };
  const done = (count: number | null, op: string | null, motion: string | null, arg: string | null, action: string | null): Parsed =>
    ({ status: 'done', command: { count, op, motion, arg, action } });
  const pending: Parsed = { status: 'pending' };

  const before = readCount();
  if (i === keys.length) return pending;
  let k = keys[i++];
  let op: string | null = null;
  if (k in SHORTCUTS) return done(before, SHORTCUTS[k][0], SHORTCUTS[k][1], null, null);
  if (ACTIONS.includes(k)) return done(before, null, null, null, k);
  if (OPERATORS.includes(k)) {
    op = k;
    const after = readCount();
    if (i === keys.length) return pending;
    k = keys[i++];
    // en: Counts multiply: 2d3w deletes six words.
    // pt: As contagens se multiplicam: 2d3w apaga seis palavras.
    const count = before === null && after === null ? null : (before ?? 1) * (after ?? 1);
    if (k === op) return done(count, op, '_', null, null);
    if (k === 'i' || k === 'a') {
      if (i === keys.length) return pending;
      const object = OBJECTS[keys[i]];
      return object ? done(count, op, k + object, null, null) : { status: 'invalid' };
    }
    return motion(count, op);
  }
  return motion(before, null);

  function motion(count: number | null, op: string | null): Parsed {
    if (k === 'g') {
      if (i === keys.length) return pending;
      const g = keys[i];
      return g === 'g' || g === 'e' || g === 'E' ? done(count, op, 'g' + g, null, null) : { status: 'invalid' };
    }
    if (CHAR_MOTIONS.includes(k)) {
      if (i === keys.length) return pending;
      return done(count, op, k, keys[i], null);
    }
    if (MOTION_KEYS.includes(k)) return done(count, op, k, null, null);
    return { status: 'invalid' };
  }
}

/* ---------- Checkpoint 12 ---------- */

function operatorRange(doc: Doc, from: Pos, m: Motion, op: string, key: string): Range | null {
  let start = from;
  let end = m.to;
  if (before(end, start)) [start, end] = [end, start];
  const startsInIndent = start.col <= doc.firstNonBlank(start.row);
  if (m.kind === 'linewise') return { kind: 'lines', first: start.row, last: end.row, start };

  let inclusive = m.kind === 'inclusive';
  // en: An exclusive motion that ends in column 0 of a later line ends at the end of the line above,
  // en: and becomes linewise if it starts in the indent.
  // pt: Um movimento exclusivo que termina na coluna 0 de uma linha seguinte termina no fim da linha
  // pt: de cima, e vira por linha se começa no recuo.
  if (!inclusive && end.col === 0 && end.row > start.row) {
    end = { row: end.row - 1, col: doc.lineLength(end.row - 1) };
    if (startsInIndent) return { kind: 'lines', first: start.row, last: end.row, start };
  }
  // en: Nothing between start and end: an empty region, which d and c leave alone.
  // pt: Nada entre o começo e o fim: uma região vazia, que d e c deixam em paz.
  if (!inclusive && samePos(start, end)) return null;
  if (inclusive) end = { row: end.row, col: Math.min(end.col + 1, doc.lineLength(end.row)) };

  // en: Vi's rule: a delete over several lines that starts in the indent and ends at the end of a
  // en: line takes whole lines.
  // pt: A regra do Vi: um d em várias linhas que começa no recuo e termina no fim de uma linha pega
  // pt: as linhas inteiras.
  if (op === 'd' && end.row > start.row && startsInIndent && /^[ \t]*$/.test(doc.line(end.row).slice(end.col))) {
    return { kind: 'lines', first: start.row, last: end.row, start };
  }
  return { kind: 'chars', start, end };
}

/* ---------- Checkpoint 13 ---------- */

function applyOperator(doc: Doc, op: string, range: Range): { cursor: Pos; register: Register | null } {
  // en: An empty buffer has nothing to delete, and the register stays as it was.
  // pt: Um buffer vazio não tem o que apagar, e o registrador fica como estava.
  if (op !== 'y' && doc.length === 0) return { cursor: { row: 0, col: 0 }, register: null };
  if (range.kind === 'lines') {
    const from = doc.lineStart(range.first);
    const to = doc.lineEnd(range.last);
    const register = { text: doc.buffer.slice(from, to) + '\n', linewise: true };
    if (op === 'y') return { cursor: range.start, register };
    if (op === 'c') {
      // en: cc keeps one empty line to type in.
      // pt: O cc deixa uma linha vazia para digitar.
      doc.delete(from, to);
      return { cursor: { row: range.first, col: 0 }, register };
    }
    if (range.last + 1 < doc.lineCount()) doc.delete(from, doc.lineStart(range.last + 1));
    else if (range.first > 0) doc.delete(doc.lineEnd(range.first - 1), to);
    else doc.delete(from, to);
    const row = Math.min(range.first, doc.lineCount() - 1);
    return { cursor: { row, col: firstNonBlankFixed(doc, row) }, register };
  }
  const from = doc.offset(range.start);
  const to = doc.offset(range.end);
  // en: An inclusive range on an empty line: d does nothing, c and y take the empty text.
  // pt: Um trecho inclusivo numa linha vazia: d não faz nada, c e y pegam o texto vazio.
  if (from === to) return { cursor: range.start, register: op === 'd' ? null : { text: '', linewise: false } };
  const register = { text: doc.buffer.slice(from, to), linewise: false };
  if (op !== 'y') doc.delete(from, to);
  return { cursor: range.start, register };
}

function put(doc: Doc, cursor: Pos, register: Register, above: boolean, count: number): Pos {
  const text = register.text.repeat(count);
  if (text === '') return cursor;
  if (register.linewise) {
    const row = above ? cursor.row : cursor.row + 1;
    if (row < doc.lineCount()) doc.insert(doc.lineStart(row), text);
    else doc.insert(doc.length, '\n' + text.slice(0, -1));
    return { row, col: firstNonBlankFixed(doc, row) };
  }
  const col = above || doc.lineLength(cursor.row) === 0 ? cursor.col : cursor.col + 1;
  doc.insert(doc.offset({ row: cursor.row, col }), text);
  // en: One line put: the cursor ends on its last character. Several: on the first.
  // pt: Uma linha colada: o cursor termina no último caractere dela. Várias: no primeiro.
  if (!text.includes('\n')) return { row: cursor.row, col: col + text.length - 1 };
  return { row: cursor.row, col };
}

/* ---------- Checkpoint 14 ---------- */

// en: ok: false is a failure; Vim leaves the cursor where the search stopped (to).
// pt: ok: false é falha; o Vim deixa o cursor onde a busca parou (to).
type TextObject = { start: Pos; to: Pos; kind: Kind; ok: boolean };

function textObject(doc: Doc, pos: Pos, key: string, count: number): TextObject | null {
  const around = key[0] === 'a';
  const what = key[1];
  if (what === 'w' || what === 'W') return wordObject(doc, pos, count, around, what === 'W');
  if (what === '"' || what === "'" || what === '`') return quoteObject(doc, pos, what, around, count);
  const open = '([{<'.indexOf(what);
  if (open >= 0) return blockObject(doc, pos, what, ')]}>'[open], around, count);
  if (what === 'p') return paragraphObject(doc, pos, count, around);
  return null;
}

// en: Back to the first character of the run of same-class characters under the cursor.
// pt: Volta ao primeiro caractere da sequência de mesma classe sob o cursor.
function backInLine(w: Walker, big: boolean): void {
  const start = charClass(w.char(), big);
  while (w.col > 0) {
    w.col--;
    if (charClass(w.char(), big) !== start) {
      w.col++;
      break;
    }
  }
}

// en: Vim's current_word: iw is the word or the blanks under the cursor; aw takes blanks with it.
// pt: O current_word do Vim: iw é a palavra ou os brancos sob o cursor; aw leva brancos junto.
function wordObject(doc: Doc, pos: Pos, count: number, around: boolean, big: boolean): TextObject | null {
  const w = new Walker(doc, pos);
  const cls = () => charClass(w.char(), big);
  let inclusive = true;
  let takeWhite = false;
  backInLine(w, big);
  const start = w.pos;
  const failed = (): TextObject => ({ start, to: w.pos, kind: 'inclusive', ok: false });
  if ((cls() === 0) === around) {
    if (!endWord(w, 1, big, true, true)) return failed();
  } else {
    forwardWord(w, 1, big, true);
    if (w.col === 0) w.decl();
    else w.left();
    if (around) takeWhite = true;
  }
  for (count--; count > 0; count--) {
    inclusive = true;
    if (w.incl() === -1) return failed();
    if (around !== (cls() === 0)) {
      if (!forwardWord(w, 1, big, true) && count > 1) return failed();
      if (!w.left()) inclusive = false;
    } else if (!endWord(w, 1, big, true, true)) {
      return failed();
    }
  }
  let first = start;
  // en: No blanks after the word: aw takes the blanks before it, but never the indent.
  // pt: Sem brancos depois da palavra: o aw pega os brancos de antes, mas nunca o recuo.
  if (takeWhite && (cls() !== 0 || (w.col === 0 && !inclusive))) {
    const s = new Walker(doc, start);
    if (s.left()) {
      backInLine(s, big);
      if (charClass(s.char(), big) === 0 && s.col > 0) first = s.pos;
    }
  }
  return { start: first, to: w.pos, kind: inclusive ? 'inclusive' : 'exclusive', ok: true };
}

// en: Vim's current_quote: quotes pair up from the start of the line, and a backslash escapes.
// pt: O current_quote do Vim: as aspas formam pares a partir do começo da linha, e a barra invertida escapa.
function quoteObject(doc: Doc, pos: Pos, quote: string, around: boolean, count: number): TextObject | null {
  const line = doc.line(pos.row);
  const next = (col: number, escape: boolean): number => {
    for (;;) {
      const c = line[col];
      if (c === undefined) return -1;
      if (escape && c === '\\') {
        col++;
        if (line[col] === undefined) return -1;
      } else if (c === quote) {
        return col;
      }
      col++;
    }
  };
  const previous = (col: number): number => {
    while (col > 0) {
      col--;
      let n = 0;
      while (col - n > 0 && line[col - n - 1] === '\\') n++;
      if (n % 2 === 1) col -= n;
      else if (line[col] === quote) break;
    }
    return col;
  };

  let start = pos.col;
  let end: number;
  if (line[start] === quote) {
    // en: On a quote: is it the opening or the closing one? Count from the start of the line.
    // pt: Sobre uma aspa: é a de abrir ou a de fechar? Conta desde o começo da linha.
    const cursor = start;
    start = 0;
    for (;;) {
      start = next(start, false);
      if (start < 0 || start > cursor) return null;
      end = next(start + 1, true);
      if (end < 0) return null;
      if (start <= cursor && cursor <= end) break;
      start = end + 1;
    }
  } else {
    start = previous(start);
    if (line[start] !== quote) {
      start = next(start, false);
      if (start < 0) return null;
    }
    end = next(start + 1, true);
    if (end < 0) return null;
  }
  if (around) {
    if (isBlank(line[end + 1] ?? '')) while (isBlank(line[end + 1] ?? '')) end++;
    else while (start > 0 && isBlank(line[start - 1])) start--;
  }
  if (!around && count < 2) start++;
  const kind: Kind = around || count > 1 ? 'inclusive' : 'exclusive';
  return { start: { row: pos.row, col: start }, to: { row: pos.row, col: end }, kind, ok: true };
}

// en: Walks from the cursor to the bracket that is not closed (backward) or not opened (forward).
// pt: Anda do cursor até o parêntese que não foi fechado (para trás) ou aberto (para a frente).
function unmatched(doc: Doc, from: Pos, open: string, close: string, forward: boolean): Pos | null {
  const w = new Walker(doc, from);
  let depth = 0;
  for (;;) {
    if ((forward ? w.inc() : w.dec()) === -1) return null;
    const c = w.char();
    if (c === (forward ? open : close)) depth++;
    else if (c === (forward ? close : open)) {
      if (depth === 0) return w.pos;
      depth--;
    }
  }
}

// en: Vim's current_block: i( leaves the brackets out, and a closing bracket alone on its line
// en: leaves that line out too.
// pt: O current_block do Vim: i( deixa os parênteses de fora, e um parêntese de fechar sozinho na
// pt: linha deixa essa linha de fora também.
function blockObject(doc: Doc, pos: Pos, open: string, close: string, around: boolean, count: number): TextObject | null {
  const w = new Walker(doc, pos);
  if (open === '{') while (w.inIndent(1)) if (w.inc() !== 0) break;
  if (w.char() === open) w.col++;
  // en: Outside any block, Vim takes the next one on.
  // pt: Fora de qualquer bloco, o Vim pega o próximo.
  const inside = unmatched(doc, w.pos, open, close, false) !== null;
  let at = w.pos;
  for (let k = 0; k < count; k++) {
    const p = inside ? unmatched(doc, at, open, close, false) : unmatched(doc, at, close, open, true);
    if (!p) return null;
    at = p;
  }
  const end = unmatched(doc, at, open, close, true);
  if (!end) return null;
  const s = new Walker(doc, at);
  const e = new Walker(doc, end);
  let alone = false;
  if (!around) {
    s.incl();
    alone = e.col === 0;
    e.decl();
    while (e.inIndent(1)) {
      alone = true;
      if (e.decl() !== 0) break;
    }
  }
  if (alone) {
    e.incl();
    return { start: s.pos, to: e.pos, kind: 'exclusive', ok: true };
  }
  if (!before(e.pos, s.pos)) return { start: s.pos, to: e.pos, kind: 'inclusive', ok: true };
  // en: Nothing between the brackets: an empty range.
  // pt: Nada entre os parênteses: um trecho vazio.
  return { start: s.pos, to: s.pos, kind: 'exclusive', ok: true };
}

// en: Vim's current_par: a paragraph is a run of lines with text; ap takes the blank lines after it.
// pt: O current_par do Vim: um parágrafo é uma sequência de linhas com texto; ap leva as linhas em branco depois dele.
function paragraphObject(doc: Doc, pos: Pos, count: number, around: boolean): TextObject | null {
  const white = (row: number) => doc.isWhiteLine(row);
  const last = doc.lineCount() - 1;
  let start = pos.row;
  const whiteInFront = white(start);
  while (start > 0) {
    if (whiteInFront ? !white(start - 1) : white(start - 1)) break;
    start--;
  }
  let end = start;
  while (end <= last && white(end)) end++;
  end--;
  let i = count;
  if (!around && whiteInFront) i--;
  while (i-- > 0) {
    if (end === last) return null;
    const doWhite = !around && white(end + 1);
    if (around || !doWhite) {
      end++;
      while (end < last && !white(end + 1)) end++;
    }
    if (i === 0 && whiteInFront && around) break;
    if (around || doWhite) while (end < last && white(end + 1)) end++;
  }
  if (!whiteInFront && !white(end) && around) while (start > 0 && white(start - 1)) start--;
  return { start: { row: start, col: 0 }, to: { row: end, col: 0 }, kind: 'linewise', ok: true };
}

/* ---------- Checkpoint 15 ---------- */

// en: One change: the text before and after it, and where the cursor was when it began.
// pt: Uma mudança: o texto antes e depois dela, e onde o cursor estava quando ela começou.
type Edit = { before: string; after: string; cursor: Pos };

class History {
  done: Edit[] = [];
  undone: Edit[] = [];

  push(edit: Edit): void {
    this.done.push(edit);
    // en: A new change after an undo: what had been undone can no longer be redone.
    // pt: Uma mudança nova depois de desfazer: o que tinha sido desfeito não pode mais ser refeito.
    this.undone = [];
  }

  undo(): Edit | null {
    const edit = this.done.pop();
    if (!edit) return null;
    this.undone.push(edit);
    return edit;
  }

  redo(): Edit | null {
    const edit = this.undone.pop();
    if (!edit) return null;
    this.done.push(edit);
    return edit;
  }
}

/* ---------- Checkpoint 16 ---------- */

// en: Changes are what . repeats: every operator but y, the puts, and every way into Insert mode.
// pt: Mudanças são o que o . repete: todo operador menos o y, as colagens e todo jeito de entrar no Inserção.
function isChange(command: Command): boolean {
  if (command.op) return command.op !== 'y';
  return ['i', 'a', 'I', 'A', 'o', 'O', 'p', 'P'].includes(command.action ?? '');
}

// en: The keys that repeat a change. A new count replaces the old one, it does not multiply it.
// pt: As teclas que repetem uma mudança. Uma contagem nova troca a antiga, não multiplica.
function dotKeys(change: { command: Command; typed: string[] }, count: number | null): string[] {
  const c = change.command;
  const n = count ?? c.count;
  const keys = n === null ? [] : String(n).split('');
  if (c.action) {
    keys.push(c.action);
  } else {
    keys.push(c.op!);
    const motion = c.motion === '_' ? c.op! : c.motion!;
    keys.push(...motion.split(''));
    if (c.arg !== null) keys.push(c.arg);
  }
  return keys.concat(change.typed);
}
