/* O que vem pronto no editor de bolso: as posições, o andar de caractere em caractere do Vim, o
   documento que junta um buffer e o índice de linhas, e o laço que leva cada tecla às peças. As
   peças (pieces.ts) rodam em cima disto, e o Editor as recebe num objeto P: nos testes, a peça do
   aluno e as outras de referência; no laboratório, as que o aluno escolheu. */

/* Linha e coluna, contando de 0. A coluna conta unidades UTF-16 do JavaScript. */
type Pos = { row: number; col: number };

type Kind = 'exclusive' | 'inclusive' | 'linewise';

/* O que um movimento devolve: aonde o cursor vai, de que tipo é o trecho que ele cobre, a coluna
   desejada depois dele, e se deu certo. Um movimento que falha (ok: false) pode ter andado um
   pouco antes de falhar, como o Vim: o cursor vai para `to` e o operador é cancelado. */
type Motion = { to: Pos; kind: Kind; want: number; ok: boolean };

/* O que o editor sabe na hora de mover: a tecla do movimento, a contagem (null quando não há), a
   coluna desejada, o operador pendente, o caractere de f/t e a última busca de f/t, para ; e ,. */
type MotionContext = {
  key: string;
  count: number | null;
  want: number;
  op: string | null;
  arg: string | null;
  last: { key: string; ch: string } | null;
};

/* Um trecho para um operador: caracteres de start até end (end fica de fora), ou linhas inteiras
   de first até last. `start` é onde o cursor vai depois de um y. */
type Range =
  | { kind: 'chars'; start: Pos; end: Pos }
  | { kind: 'lines'; first: number; last: number; start: Pos };

type Register = { text: string; linewise: boolean };

/* Um comando do modo Normal, já lido: contagem, operador, movimento (ou objeto de texto) com o
   caractere de f/t, ou uma ação que não é movimento (i, p, u...). */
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

/* O contrato das três estruturas da parte 1. */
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

/* ---------- O documento ----------
   Um buffer da parte 1 e o índice de linhas, mudando juntos. O resto do editor só fala com ele. */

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

  /* Troca o texto inteiro mexendo só no meio que mudou, como o desfazer precisa: o começo e o fim
     iguais ficam onde estão, e a piece table não perde a história. */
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

/* ---------- Andar caractere por caractere ----------
   O inc() e o dec() do Vim (misc2.c). O cursor pode parar na posição depois do último caractere de
   uma linha, a "posição do NUL": é ali que o Vim descobre que a linha acabou.

   inc(): 0 andou na linha; 2 andou e caiu na posição do NUL; 1 pulou para a linha seguinte;
          -1 já estava no fim do arquivo.
   dec(): 0 voltou na linha; 1 voltou para a posição do NUL da linha anterior; -1 já estava no
          começo do arquivo. */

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

  /* O caractere sob o cursor, ou '' na posição do NUL. */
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

  /* Como inc() e dec(), mas sem parar na posição do NUL de uma linha que tem texto. */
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

  /* Um para a esquerda ou para a direita sem sair da linha; false se não deu. */
  left(): boolean {
    if (this.col === 0) return false;
    this.col--;
    return true;
  }

  /* Só brancos antes do cursor na linha (o inindent do Vim). */
  inIndent(extra = 0): boolean {
    return this.doc.firstNonBlank(this.row) >= this.col + extra;
  }
}

/* O movimento de dd, cc e yy, que o Vim chama de _: `count` linhas a partir da do cursor, por
   linha. O cursor vai para o primeiro não branco da última, menos no y, que não mexe nele. Vem
   pronto: o leitor de comandos devolve `_` quando o operador é digitado duas vezes. */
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

/* ---------- O editor ----------
   O laço: cada tecla entra por key(), e as peças decidem o que ela faz. */

type Mode = 'normal' | 'insert' | 'command';

type Change = { command: Command; typed: string[] };

/* Uma tecla e o que o editor sabia depois dela: o que o laboratório mostra na fita. */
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
  /* O texto do último :w, ou o da abertura: voltar a ele com u ou Ctrl-R apaga o [+], como no Vim. */
  savedText: string;
  trace: TraceEntry[] = [];
  /* Chamado por :w com o texto do arquivo; devolve uma mensagem de erro ou null. */
  onWrite: ((content: string) => string | null) | null = null;
  onQuit: (() => void) | null = null;
  /* As mensagens da linha de status, como as do Vim em inglês. A página as troca pelas do idioma dela. */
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
    /* O texto mudou no caminho, ainda que no fim fique igual: o Vim guarda essa mudança também. */
    touched: boolean;
  } | null = null;

  constructor(content: string, readonly P: TestPieces, kind: BufferKind = 'pieces') {
    const opened = P.openText(content);
    this.doc = new Doc(opened.text, P, kind);
    this.finalNewline = opened.finalNewline;
    this.savedText = opened.text;
    this.history = new P.History();
  }

  /* O arquivo como ficaria gravado. */
  content(): string {
    return this.P.saveText(this.doc.text(), this.finalNewline);
  }

  lines(): string[] {
    const out: string[] = [];
    for (let r = 0; r < this.doc.lineCount(); r++) out.push(this.doc.line(r));
    return out;
  }

  /* Uma sequência na notação do Vim: "d2w", "cwazul<Esc>". */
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

    // Onde a mudança começa, que o u devolve: o menor entre o cursor e o fim do movimento.
    let saved: Pos;
    let range: Range | null;
    if (isTextObject(cmd.motion!)) {
      const object = this.P.textObject(this.doc, this.cursor, cmd.motion!, cmd.count ?? 1);
      if (!object?.ok) {
        // Sem objeto, o cursor fica onde a busca parou, e a coluna dele passa a ser a desejada.
        if (object) this.cursor = this.clampNormal(object.to);
        this.want = this.cursor.col;
        return this.beep();
      }
      saved = before(object.to, object.start) ? object.to : object.start;
      // O operador trabalha a partir do começo do objeto, mesmo num vazio: ci( em f() digita entre os
      // parênteses, esteja o cursor onde estiver.
      this.cursor = object.start;
      range = this.P.operatorRange(this.doc, object.start, { to: object.to, kind: object.kind, want: this.want, ok: true }, cmd.op);
    } else {
      const m = this.motion(cmd);
      if (!m) return;
      saved = before(m.to, this.cursor) ? m.to : this.cursor;
      range = this.P.operatorRange(this.doc, this.cursor, m, cmd.op);
    }
    if (!range) {
      // Região vazia (dh na coluna 0): o d não muda o texto, mas deixa um passo no desfazer, como
      // no Vim; o y guarda o texto vazio e o c só entra no modo Inserção.
      if (cmd.op === 'y') this.register = { text: '', linewise: false };
      if (cmd.op === 'd') this.changed(cmd, [], textBefore, saved, true);
      if (cmd.op === 'c') {
        this.mode = 'insert';
        this.insertRun = { command: cmd, count: 1, typed: [], before: textBefore, cursor: saved, touched: true };
      }
      return;
    }
    this.lastRange = range;
    // O cc de várias linhas apaga primeiro as de baixo, com o cursor na segunda: é dali que o Vim
    // começa a lembrar a mudança.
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

  /* Chama a peça do movimento. Um movimento que falha apita, e o cursor fica onde ele parou. */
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
      // O o e o O guardam a linha de onde saíram; os outros, o lugar onde o texto vai entrar.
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
        // Se o comando falha (ci" numa linha sem aspas), o que foi digitado depois dele não vale: as
        // teclas que sobram seriam lidas como comandos. A última mudança fica como estava.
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

  /* Uma mudança completa: vai para o histórico do desfazer e vira a última mudança do ponto. */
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
    // O 3 de "3ia<Esc>": o texto digitado entra mais duas vezes.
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

/* Onde o Vim põe o cursor depois de u e Ctrl-R (u_undoredo, em undo.c). `from` é o texto antes do
   passo, `to` o texto depois, `saved` onde o cursor estava quando a mudança começou. */
function undoCursor(from: string[], to: string[], saved: Pos, cursor: Pos): Pos {
  let top = 0;
  while (top < from.length && top < to.length && from[top] === to[top]) top++;
  let tail = 0;
  while (tail < from.length - top && tail < to.length - top && from[from.length - 1 - tail] === to[to.length - 1 - tail]) tail++;
  // Linhas iguais deixam a troca ambígua ("a", "a" virando "a"): ela sobe até perto do cursor
  // salvo, onde o Vim a registrou.
  const removed = from.length - top - tail;
  const added = to.length - top - tail;
  const block = removed > 0 ? from : to;
  const size = removed + added;
  while ((removed === 0 || added === 0) && size > 0 && top > saved.row + 1 && block[top - 1] === block[top + size - 1]) {
    top--;
    tail++;
  }
  // Uma mudança que não mudou nada (x numa linha vazia) devolve o cursor para onde ele estava.
  if (removed === 0 && added === 0) return saved;

  // Se o cursor salvo cai no trecho trocado (ou na linha logo antes ou depois), ele volta para lá;
  // senão o cursor vai para a primeira linha trocada.
  let row: number;
  let col = cursor.col;
  if (saved.row >= top - 1 && saved.row <= top + added) {
    row = saved.row;
    col = saved.col;
  } else {
    row = top;
  }
  row = Math.min(row, to.length - 1);
  // Uma linha só de diferença é o caso do o: o cursor volta para a linha de onde ele saiu.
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
