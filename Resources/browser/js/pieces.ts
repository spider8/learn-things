/* The pocket browser's reference pieces. Each snippet between two "Checkpoint N" markers is the
   solution of a checkpoint, and the app shows only that snippet. The comments inside the snippets
   come in en/pt pairs: the app keeps only the one in the learner's language. */

/* ---------- Checkpoint 1 ---------- */

// en: The few named references the course knows. The ones marked legacy also work without the
// en: semicolon, as they did before HTML5.
// pt: As poucas referências por nome que o curso conhece. As marcadas como antigas funcionam
// pt: também sem o ponto e vírgula, como antes do HTML5.
const NAMED_REFERENCES: Record<string, { char: string; legacy: boolean }> = {
  amp: { char: '&', legacy: true },
  lt: { char: '<', legacy: true },
  gt: { char: '>', legacy: true },
  quot: { char: '"', legacy: true },
  nbsp: { char: '\u00a0', legacy: true },
  copy: { char: '©', legacy: true },
  apos: { char: "'", legacy: false },
  mdash: { char: '—', legacy: false },
  ndash: { char: '–', legacy: false },
  hellip: { char: '…', legacy: false },
};

// en: Inside these elements the text is raw: no tags until the matching end tag. In title and
// en: textarea the references still work.
// pt: Dentro destes elementos o texto é bruto: nenhuma tag até a de fim correspondente. Em title
// pt: e textarea as referências continuam valendo.
const RAW_TEXT = new Set(['style', 'script']);
const ESCAPABLE_RAW_TEXT = new Set(['title', 'textarea']);

function tokenize(html: string): Token[] {
  const input = html.replace(/\r\n?/g, '\n');
  const tokens: Token[] = [];
  let i = 0;
  let text = '';

  const flushText = () => {
    if (text) tokens.push({ type: 'text', data: text });
    text = '';
  };
  const isSpace = (c: string) => c === ' ' || c === '\t' || c === '\n' || c === '\f';
  const isLetter = (c: string) => /^[A-Za-z]$/.test(c);

  // en: A reference at input[i], which is '&'. Returns the characters and where to continue.
  // pt: Uma referência em input[i], que é '&'. Devolve os caracteres e onde continuar.
  const reference = (inAttribute: boolean): { chars: string; next: number } => {
    const rest = input.slice(i + 1);
    const numeric = /^#([xX]([0-9a-fA-F]+)|([0-9]+));?/.exec(rest);
    if (numeric) {
      const code = numeric[2] !== undefined ? parseInt(numeric[2], 16) : parseInt(numeric[3], 10);
      const valid = code > 0 && code <= 0x10ffff && !(code >= 0xd800 && code <= 0xdfff);
      return { chars: valid ? String.fromCodePoint(code) : '\ufffd', next: i + 1 + numeric[0].length };
    }
    const run = /^[A-Za-z0-9]*/.exec(rest)![0];
    const whole = NAMED_REFERENCES[run];
    if (whole && rest[run.length] === ';') return { chars: whole.char, next: i + 1 + run.length + 1 };
    // en: Without the semicolon, the longest legacy name at the start of the run: &copyx is ©x.
    // en: In an attribute, not when a letter, a digit or '=' follows: ?a=1&copy=2 is a link,
    // en: not a copyright sign.
    // pt: Sem o ponto e vírgula, o nome antigo mais longo no começo da sequência: &copyx é ©x.
    // pt: Num atributo, não quando vem uma letra, um dígito ou '=': ?a=1&copy=2 é um link, e não
    // pt: um sinal de copyright.
    for (let length = run.length; length > 0; length--) {
      const ref = NAMED_REFERENCES[run.slice(0, length)];
      if (!ref || !ref.legacy) continue;
      if (inAttribute && /[A-Za-z0-9=]/.test(rest[length] ?? '')) break;
      return { chars: ref.char, next: i + 1 + length };
    }
    return { chars: '&', next: i + 1 };
  };

  const rawText = (name: string, escapable: boolean) => {
    const end = new RegExp(`</${name}(?=[\\t\\n\\f />])`, 'i');
    const found = end.exec(input.slice(i));
    const stop = found ? i + found.index : input.length;
    while (i < stop) {
      if (escapable && input[i] === '&') {
        const ref = reference(false);
        text += ref.chars;
        i = ref.next;
      } else {
        text += input[i++];
      }
    }
    flushText();
  };

  const tag = (): Token | null => {
    // en: input[i] is '<'. Start tag, end tag, comment, doctype, or just a '<' in the text.
    // pt: input[i] é '<'. Tag de início, de fim, comentário, doctype, ou só um '<' no texto.
    const next = input[i + 1] ?? '';
    if (input.startsWith('<!--', i)) {
      // en: <!--> and <!---> are empty comments that close themselves.
      // pt: <!--> e <!---> são comentários vazios que se fecham sozinhos.
      const empty = /^<!---?>/.exec(input.slice(i));
      if (empty) {
        i += empty[0].length;
        return { type: 'comment', data: '' };
      }
      // en: --!> closes a comment too, as a forgiving -->.
      // pt: --!> também fecha um comentário, como um --> mal escrito.
      const end = /--!?>/.exec(input.slice(i + 4));
      if (end) {
        const data = input.slice(i + 4, i + 4 + end.index);
        i += 4 + end.index + end[0].length;
        return { type: 'comment', data };
      }
      // en: A comment the page never closes ends with it, without the dashes that were starting
      // en: its --> or --!>.
      // pt: Um comentário que a página nunca fecha termina com ela, sem os traços que começavam
      // pt: o seu --> ou --!>.
      const data = input.slice(i + 4).replace(/--!$|-{1,2}$/, '');
      i = input.length;
      return { type: 'comment', data };
    }
    if (/^<!doctype/i.test(input.slice(i, i + 9))) {
      const end = input.indexOf('>', i);
      const name = input.slice(i + 9, end < 0 ? input.length : end).replace(/^[\t\n\f ]+/, '').split(/[\t\n\f ]/)[0].toLowerCase();
      i = end < 0 ? input.length : end + 1;
      return { type: 'doctype', name };
    }
    if (next === '!' || next === '?' || (next === '/' && i + 2 < input.length && !isLetter(input[i + 2]) && input[i + 2] !== '>')) {
      // en: A bogus comment: everything up to the next '>'.
      // pt: Um comentário falso: tudo até o próximo '>'.
      const start = next === '/' ? i + 2 : i + 1;
      const end = input.indexOf('>', i);
      const data = input.slice(next === '!' ? i + 2 : start, end < 0 ? input.length : end);
      i = end < 0 ? input.length : end + 1;
      return { type: 'comment', data };
    }
    if (next === '/' && input[i + 2] === '>') {
      i += 3;
      return null;
    }
    const isEnd = next === '/';
    if (!isLetter(isEnd ? input[i + 2] ?? '' : next)) return null;
    i += isEnd ? 2 : 1;
    let name = '';
    while (i < input.length && !isSpace(input[i]) && input[i] !== '/' && input[i] !== '>') name += input[i++];
    const attrs: Attr[] = [];
    let selfClosing = false;
    let closed = false;
    while (i < input.length) {
      const c = input[i];
      if (isSpace(c)) { i++; continue; }
      if (c === '>') { i++; closed = true; break; }
      if (c === '/') {
        i++;
        if (input[i] === '>') { selfClosing = true; closed = true; i++; break; }
        continue;
      }
      let attrName = input[i++];
      while (i < input.length && !isSpace(input[i]) && !'/>='.includes(input[i])) attrName += input[i++];
      while (isSpace(input[i] ?? '')) i++;
      let value = '';
      if (input[i] === '=') {
        i++;
        while (isSpace(input[i] ?? '')) i++;
        const quote = input[i] === '"' || input[i] === "'" ? input[i++] : '';
        while (i < input.length) {
          const v = input[i];
          if (quote ? v === quote : isSpace(v) || v === '>') break;
          if (v === '&') {
            const ref = reference(true);
            value += ref.chars;
            i = ref.next;
          } else {
            value += v;
            i++;
          }
        }
        if (quote) i++;
      }
      // en: A repeated attribute is dropped: the first one wins.
      // pt: Um atributo repetido é descartado: vale o primeiro.
      const lower = attrName.toLowerCase();
      if (!attrs.some(a => a.name === lower)) attrs.push({ name: lower, value });
    }
    // en: A tag the page cuts off before its '>' is dropped, and the page ends there.
    // pt: Uma tag que a página corta antes do '>' é descartada, e a página acaba ali.
    if (!closed) return null;
    name = name.toLowerCase();
    return isEnd ? { type: 'end', name } : { type: 'start', name, attrs, selfClosing };
  };

  while (i < input.length) {
    const c = input[i];
    if (c === '&') {
      const ref = reference(false);
      text += ref.chars;
      i = ref.next;
    } else if (c === '<') {
      const start = i;
      const token = tag();
      if (token === null && i === start) {
        text += c;
        i++;
        continue;
      }
      if (token === null) continue;
      flushText();
      tokens.push(token);
      if (token.type === 'start' && RAW_TEXT.has(token.name)) rawText(token.name, false);
      if (token.type === 'start' && ESCAPABLE_RAW_TEXT.has(token.name)) rawText(token.name, true);
    } else {
      text += c;
      i++;
    }
  }
  flushText();
  return tokens;
}

/* ---------- Checkpoint 2 ---------- */

// en: Elements that close an open <p> when they start.
// pt: Elementos que fecham um <p> aberto quando começam.
const CLOSES_P = new Set([
  'address', 'article', 'aside', 'blockquote', 'div', 'dl', 'footer', 'header', 'main', 'nav', 'ol', 'p',
  'section', 'ul', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'hr', 'pre',
]);
const HEADINGS = new Set(['h1', 'h2', 'h3', 'h4', 'h5', 'h6']);
const VOID = new Set(['area', 'base', 'br', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'wbr']);
const IN_HEAD = new Set(['base', 'link', 'meta', 'style', 'title', 'script']);
// en: Elements a closing tag cannot pass: "special" in the specification.
// pt: Elementos que uma tag de fim não atravessa: "special" na especificação.
const SPECIAL = new Set([...CLOSES_P, 'body', 'head', 'html', 'li', 'br', 'img', 'meta', 'link', 'base', 'style', 'title', 'script']);

function buildTree(tokens: Token[]): DocumentNode {
  const doc = createDocument();
  const open: ElementNode[] = [];
  let head: ElementNode | null = null;
  let mode: 'initial' | 'before-head' | 'in-head' | 'after-head' | 'in-body' | 'after-body' | 'after-after-body' = 'initial';

  const current = () => open[open.length - 1];
  const insert = (tag: string, attrs: Attr[] = []) => {
    const el = createElement(tag, attrs);
    appendChild(current() ?? doc, el);
    open.push(el);
    return el;
  };
  const insertText = (data: string) => {
    const parent = current();
    const last = parent.children[parent.children.length - 1];
    if (last && last.kind === 'text') last.data += data;
    else appendChild(parent, createText(data));
  };
  const popUntil = (match: (el: ElementNode) => boolean) => {
    while (open.length) if (match(open.pop()!)) return;
  };
  // en: Is an element with this name open, with nothing in between that blocks it? The list scope
  // en: also stops at ul and ol, so a </li> does not close an item of an outer list.
  // pt: Há um elemento com este nome aberto, sem nada no meio que o bloqueie? O escopo de lista
  // pt: para também em ul e ol, para um </li> não fechar o item de uma lista de fora.
  const inScope = (names: Set<string> | string, list = false) => {
    for (let k = open.length - 1; k >= 0; k--) {
      const tag = open[k].tag;
      if (typeof names === 'string' ? tag === names : names.has(tag)) return true;
      if (tag === 'html' || (list && (tag === 'ul' || tag === 'ol'))) return false;
    }
    return false;
  };
  const closeP = () => {
    if (inScope('p')) popUntil(el => el.tag === 'p');
  };
  const leadingSpace = (data: string) => /^[ \t\n\f]*/.exec(data)![0];
  // en: A second <html> or <body> makes no new element: its attributes go to the one already
  // en: there, unless it has them.
  // pt: Um segundo <html> ou <body> não cria outro elemento: os atributos vão para o que já
  // pt: existe, se ele ainda não os tem.
  const addMissing = (el: ElementNode | undefined, attrs: Attr[]) => {
    if (!el) return;
    for (const a of attrs) if (!(a.name in el.attrs)) el.attrs[a.name] = a.value;
  };

  const process = (token: Token): void => {
    // en: The text of a style, script, title or textarea goes into it as it is. The next end
    // en: tag is always its own: the tokenizer lets no other tag through.
    // pt: O texto de um style, script, title ou textarea entra nele como está. A próxima tag de
    // pt: fim é sempre a dele: o tokenizador não deixa passar outra.
    const top = current();
    if (top && (RAW_TEXT.has(top.tag) || ESCAPABLE_RAW_TEXT.has(top.tag))) {
      if (token.type === 'text') { insertText(token.data); return; }
      if (token.type === 'end') { open.pop(); return; }
    }
    switch (mode) {
      case 'initial': {
        if (token.type === 'doctype') return;
        if (token.type === 'comment') { appendChild(doc, createComment(token.data)); return; }
        if (token.type === 'text') {
          const rest = token.data.slice(leadingSpace(token.data).length);
          if (!rest) return;
          token = { type: 'text', data: rest };
        }
        if (token.type === 'start' && token.name === 'html') {
          insert('html', token.attrs);
          mode = 'before-head';
          return;
        }
        if (token.type === 'end' && !['head', 'body', 'html', 'br'].includes(token.name)) return;
        insert('html');
        mode = 'before-head';
        return process(token);
      }
      case 'before-head': {
        if (token.type === 'comment') { appendChild(current(), createComment(token.data)); return; }
        if (token.type === 'doctype') return;
        if (token.type === 'text') {
          const rest = token.data.slice(leadingSpace(token.data).length);
          if (!rest) return;
          token = { type: 'text', data: rest };
        }
        if (token.type === 'start' && token.name === 'html') { addMissing(open[0], token.attrs); return; }
        if (token.type === 'start' && token.name === 'head') {
          head = insert('head', token.attrs);
          mode = 'in-head';
          return;
        }
        if (token.type === 'end' && !['head', 'body', 'html', 'br'].includes(token.name)) return;
        head = insert('head');
        mode = 'in-head';
        return process(token);
      }
      case 'in-head': {
        if (token.type === 'text') {
          const space = leadingSpace(token.data);
          if (space) insertText(space);
          if (space.length === token.data.length) return;
          token = { type: 'text', data: token.data.slice(space.length) };
        } else if (token.type === 'comment') {
          appendChild(current(), createComment(token.data));
          return;
        } else if (token.type === 'start' && token.name === 'html') {
          addMissing(open[0], token.attrs);
          return;
        } else if (token.type === 'doctype' || (token.type === 'start' && token.name === 'head')) {
          return;
        } else if (token.type === 'start' && IN_HEAD.has(token.name)) {
          insert(token.name, token.attrs);
          if (VOID.has(token.name)) open.pop();
          return;
        } else if (token.type === 'end' && IN_HEAD.has(token.name) && current().tag === token.name) {
          open.pop();
          return;
        } else if (token.type === 'end' && token.name === 'head') {
          open.pop();
          mode = 'after-head';
          return;
        } else if (token.type === 'end' && !['body', 'html', 'br'].includes(token.name)) {
          return;
        }
        open.pop();
        mode = 'after-head';
        return process(token);
      }
      case 'after-head': {
        if (token.type === 'text') {
          const space = leadingSpace(token.data);
          if (space) insertText(space);
          if (space.length === token.data.length) return;
          token = { type: 'text', data: token.data.slice(space.length) };
        } else if (token.type === 'comment') {
          appendChild(current(), createComment(token.data));
          return;
        } else if (token.type === 'start' && token.name === 'html') {
          addMissing(open[0], token.attrs);
          return;
        } else if (token.type === 'doctype' || (token.type === 'start' && token.name === 'head')) {
          return;
        } else if (token.type === 'start' && token.name === 'body') {
          insert('body', token.attrs);
          mode = 'in-body';
          return;
        } else if (token.type === 'start' && IN_HEAD.has(token.name) && head) {
          // en: A head element that came late still goes into the head.
          // pt: Um elemento de head que chegou tarde ainda vai para o head.
          open.push(head);
          mode = 'in-head';
          process(token);
          open.splice(open.indexOf(head), 1);
          mode = 'after-head';
          return;
        } else if (token.type === 'end' && !['body', 'html', 'br'].includes(token.name)) {
          return;
        }
        insert('body');
        mode = 'in-body';
        return process(token);
      }
      case 'in-body': {
        if (token.type === 'text') { insertText(token.data); return; }
        if (token.type === 'comment') { appendChild(current(), createComment(token.data)); return; }
        if (token.type === 'doctype') return;
        if (token.type === 'start') {
          const name = token.name;
          if (name === 'html') { addMissing(open[0], token.attrs); return; }
          if (name === 'body') {
            if (open[1]?.tag === 'body') addMissing(open[1], token.attrs);
            return;
          }
          if (name === 'head') return;
          if (IN_HEAD.has(name)) {
            insert(name, token.attrs);
            if (VOID.has(name)) open.pop();
            return;
          }
          if (CLOSES_P.has(name)) closeP();
          if (HEADINGS.has(name) && HEADINGS.has(current().tag)) open.pop();
          if (name === 'li') {
            // en: A new item closes the open one, unless a list or a block other than
            // en: address, div and p stands between them.
            // pt: Um item novo fecha o aberto, a menos que uma lista ou um bloco que não seja
            // pt: address, div ou p fique entre os dois.
            for (let k = open.length - 1; k >= 0; k--) {
              const tag = open[k].tag;
              if (tag === 'li') {
                popUntil(el => el.tag === 'li');
                break;
              }
              if (SPECIAL.has(tag) && !['address', 'div', 'p'].includes(tag)) break;
            }
            closeP();
          }
          insert(name, token.attrs);
          if (VOID.has(name)) open.pop();
          return;
        }
        // en: End tags.
        // pt: Tags de fim.
        const name = token.name;
        if (name === 'body' || name === 'html') {
          mode = 'after-body';
          if (name === 'html') process(token);
          return;
        }
        if (name === 'p') {
          if (!inScope('p')) insert('p');
          closeP();
          return;
        }
        if (name === 'br') {
          insert('br');
          open.pop();
          return;
        }
        if (name === 'li') {
          if (!inScope('li', true)) return;
          popUntil(el => el.tag === 'li');
          return;
        }
        if (HEADINGS.has(name)) {
          if (!inScope(HEADINGS)) return;
          popUntil(el => HEADINGS.has(el.tag));
          return;
        }
        if (CLOSES_P.has(name)) {
          if (!inScope(name)) return;
          popUntil(el => el.tag === name);
          return;
        }
        // en: Any other end tag: close the nearest open element with this name, unless a special
        // en: element is in the way.
        // pt: Qualquer outra tag de fim: fecha o elemento aberto mais próximo com este nome, a
        // pt: menos que um elemento especial esteja no caminho.
        for (let k = open.length - 1; k >= 0; k--) {
          if (open[k].tag === name) {
            open.length = k;
            return;
          }
          if (SPECIAL.has(open[k].tag)) return;
        }
        return;
      }
      case 'after-body': {
        if (token.type === 'comment') { appendChild(open[0], createComment(token.data)); return; }
        if (token.type === 'doctype') return;
        if (token.type === 'text' && !token.data.slice(leadingSpace(token.data).length)) {
          // en: Whitespace after </body> still goes into the body.
          // pt: Espaço depois de </body> ainda vai para o body.
          mode = 'in-body';
          process(token);
          mode = 'after-body';
          return;
        }
        if (token.type === 'start' && token.name === 'html') { addMissing(open[0], token.attrs); return; }
        if (token.type === 'end' && token.name === 'html') { mode = 'after-after-body'; return; }
        mode = 'in-body';
        return process(token);
      }
      case 'after-after-body': {
        // en: After </html>, a comment belongs to the document itself, next to <html>.
        // pt: Depois de </html>, um comentário é do próprio documento, ao lado do <html>.
        if (token.type === 'comment') { appendChild(doc, createComment(token.data)); return; }
        if (token.type === 'doctype') return;
        if (token.type === 'start' && token.name === 'html') { addMissing(open[0], token.attrs); return; }
        if (token.type === 'text' && !token.data.slice(leadingSpace(token.data).length)) {
          mode = 'in-body';
          process(token);
          mode = 'after-after-body';
          return;
        }
        mode = 'in-body';
        return process(token);
      }
    }
  };

  for (const token of tokens) process(token);
  // en: The end of the page closes a style, script or title that never got its end tag.
  // pt: O fim da página fecha um style, script ou title que nunca ganhou a tag de fim.
  const last = current();
  if (last && (RAW_TEXT.has(last.tag) || ESCAPABLE_RAW_TEXT.has(last.tag))) open.pop();
  // en: An empty document still gets html, head and body.
  // pt: Um documento vazio ainda ganha html, head e body.
  if (mode === 'initial') process({ type: 'end', name: 'html' });
  if (mode === 'before-head') process({ type: 'end', name: 'html' });
  if (mode === 'in-head' || mode === 'after-head') process({ type: 'end', name: 'body' });
  return doc;
}

/* ---------- Checkpoint 3 ---------- */

function tokenizeCSS(css: string): CssToken[] {
  const input = css.replace(/\r\n?|\f/g, '\n');
  const tokens: CssToken[] = [];
  let i = 0;
  const isNameStart = (c: string) => /[A-Za-z_\u0080-\uffff]/.test(c);
  const isName = (c: string) => /[A-Za-z0-9_\-\u0080-\uffff]/.test(c);
  // en: An identifier can start with a letter, '_', or a '-' followed by one of those or another '-'.
  // pt: Um identificador começa por letra, '_', ou um '-' seguido de um desses ou de outro '-'.
  const startsIdent = (k: number) =>
    isNameStart(input[k] ?? '') || (input[k] === '-' && (isNameStart(input[k + 1] ?? '') || input[k + 1] === '-'));
  const startsNumber = (k: number) => {
    const c = input[k] ?? '';
    const n = input[k + 1] ?? '';
    if (/[0-9]/.test(c)) return true;
    if (c === '.') return /[0-9]/.test(n);
    if (c === '+' || c === '-') return /[0-9]/.test(n) || (n === '.' && /[0-9]/.test(input[k + 2] ?? ''));
    return false;
  };
  const name = () => {
    let out = '';
    while (i < input.length && isName(input[i])) out += input[i++];
    return out;
  };
  while (i < input.length) {
    const c = input[i];
    if (input.startsWith('/*', i)) {
      const end = input.indexOf('*/', i + 2);
      i = end < 0 ? input.length : end + 2;
    } else if (/[ \t\n]/.test(c)) {
      while (/[ \t\n]/.test(input[i] ?? '')) i++;
      tokens.push({ type: 'whitespace' });
    } else if (c === '"' || c === "'") {
      let value = '';
      i++;
      while (i < input.length && input[i] !== c && input[i] !== '\n') value += input[i++];
      if (input[i] === c) i++;
      tokens.push({ type: 'string', value });
    } else if (startsNumber(i)) {
      const m = /^[+-]?(\d*\.\d+|\d+)/.exec(input.slice(i))!;
      i += m[0].length;
      const value = Number(m[0]);
      if (input[i] === '%') {
        i++;
        tokens.push({ type: 'percentage', value });
      } else if (startsIdent(i)) {
        tokens.push({ type: 'dimension', value, unit: name() });
      } else {
        tokens.push({ type: 'number', value });
      }
    } else if (startsIdent(i)) {
      const value = name();
      if (input[i] === '(') {
        i++;
        tokens.push({ type: 'function', value });
      } else {
        tokens.push({ type: 'ident', value });
      }
    } else if (c === '#' && isName(input[i + 1] ?? '')) {
      i++;
      // en: '#' + an identifier is an id; '#1a' is a hash, but not an id.
      // pt: '#' + um identificador é um id; '#1a' é um hash, mas não um id.
      const id = startsIdent(i);
      tokens.push({ type: 'hash', value: name(), id });
    } else if (c === '@' && startsIdent(i + 1)) {
      i++;
      tokens.push({ type: 'at-keyword', value: name() });
    } else if (c === ':') { i++; tokens.push({ type: 'colon' }); }
    else if (c === ';') { i++; tokens.push({ type: 'semicolon' }); }
    else if (c === ',') { i++; tokens.push({ type: 'comma' }); }
    else if ('()[]{}'.includes(c)) { i++; tokens.push({ type: c as '(' }); }
    else { i++; tokens.push({ type: 'delim', value: c }); }
  }
  return tokens;
}

function parseStylesheet(css: string): Rule[] {
  const tokens = tokenizeCSS(css);
  const rules: Rule[] = [];
  let i = 0;
  const closing: Record<string, string> = { '{': '}', '(': ')', '[': ']', function: ')' };

  // en: Skips a block or a function call whose opening token is at i, nested ones included.
  // pt: Pula um bloco ou uma chamada de função cujo token de abertura está em i, com os de dentro.
  const skipBlock = () => {
    const stack = [closing[tokens[i].type]];
    i++;
    while (i < tokens.length && stack.length) {
      const t = tokens[i++];
      if (closing[t.type]) stack.push(closing[t.type]);
      else if (t.type === stack[stack.length - 1]) stack.pop();
    }
  };

  const declarations = (body: CssToken[]): Declaration[] => {
    const out: Declaration[] = [];
    // en: Split at the semicolons that are not inside a pair of delimiters, with the same stack
    // en: of expected closers that skipBlock keeps.
    // pt: Corta nos ponto e vírgulas que não estão dentro de um par de delimitadores, com a mesma
    // pt: pilha de fechamentos esperados do skipBlock.
    const parts: CssToken[][] = [[]];
    const stack: string[] = [];
    for (const t of body) {
      if (closing[t.type]) stack.push(closing[t.type]);
      else if (t.type === stack[stack.length - 1]) stack.pop();
      if (t.type === 'semicolon' && !stack.length) parts.push([]);
      else parts[parts.length - 1].push(t);
    }
    for (const part of parts) {
      const list = part.slice();
      while (list[0]?.type === 'whitespace') list.shift();
      if (list[0]?.type !== 'ident') continue;
      const name = list.shift() as { type: 'ident'; value: string };
      while (list[0]?.type === 'whitespace') list.shift();
      if (list[0]?.type !== 'colon') continue;
      list.shift();
      while (list[0]?.type === 'whitespace') list.shift();
      while (list[list.length - 1]?.type === 'whitespace') list.pop();
      // en: "! important" at the end, with any whitespace, and any case.
      // pt: "! important" no fim, com qualquer espaço e qualquer caixa.
      let important = false;
      const last = list[list.length - 1];
      if (last?.type === 'ident' && last.value.toLowerCase() === 'important') {
        let k = list.length - 2;
        while (list[k]?.type === 'whitespace') k--;
        const bang = list[k];
        if (bang?.type === 'delim' && bang.value === '!') {
          important = true;
          list.length = k;
          while (list[list.length - 1]?.type === 'whitespace') list.pop();
        }
      }
      if (list.length) out.push({ name: name.value.toLowerCase(), value: list, important });
    }
    return out;
  };

  while (i < tokens.length) {
    const t = tokens[i];
    if (t.type === 'whitespace') { i++; continue; }
    if (t.type === 'at-keyword') {
      // en: At-rules (@media, @font-face) are outside the course: skip to ';' or past the block.
      // en: A ';' inside parentheses, as in url(a;b), does not end the rule.
      // pt: As regras com @ (@media, @font-face) estão fora do curso: pula até ';' ou o fim do bloco.
      // pt: Um ';' dentro de parênteses, como em url(a;b), não termina a regra.
      while (i < tokens.length && tokens[i].type !== 'semicolon' && tokens[i].type !== '{') {
        if (tokens[i].type === '(' || tokens[i].type === 'function' || tokens[i].type === '[') skipBlock();
        else i++;
      }
      if (tokens[i]?.type === '{') skipBlock();
      else i++;
      continue;
    }
    const prelude: CssToken[] = [];
    while (i < tokens.length && tokens[i].type !== '{') prelude.push(tokens[i++]);
    // en: A rule without a block, at the end of the sheet, is dropped.
    // pt: Uma regra sem bloco, no fim da folha, é descartada.
    if (i >= tokens.length) break;
    const start = i + 1;
    skipBlock();
    const end = tokens[i - 1]?.type === '}' && i - 1 >= start ? i - 1 : i;
    rules.push({ prelude, declarations: declarations(tokens.slice(start, end)) });
  }
  return rules;
}

/* ---------- Checkpoint 4 ---------- */

// en: A selector list from the tokens of a rule's prelude, or null if any part is outside what
// en: the course supports: then the whole rule is dropped, as browsers do.
// pt: Uma lista de seletores a partir dos tokens do começo da regra, ou null se alguma parte está
// pt: fora do que o curso cobre: aí a regra inteira cai, como fazem os navegadores.
function parseSelectors(tokens: CssToken[]): Selector[] | null {
  const groups: CssToken[][] = [[]];
  for (const t of tokens) {
    if (t.type === 'comma') groups.push([]);
    else groups[groups.length - 1].push(t);
  }
  const out: Selector[] = [];
  for (const group of groups) {
    const list = group.slice();
    while (list[0]?.type === 'whitespace') list.shift();
    while (list[list.length - 1]?.type === 'whitespace') list.pop();
    if (!list.length) return null;
    const compounds: Compound[] = [];
    let compound: Compound | null = null;
    let combinator: ' ' | '>' | null = null;
    let k = 0;
    while (k < list.length) {
      const t = list[k];
      if (t.type === 'whitespace' || (t.type === 'delim' && t.value === '>')) {
        if (!compound) return null;
        // en: Whitespace around '>' does not count; whitespace alone is the descendant combinator.
        // pt: Espaço em volta de '>' não conta; espaço sozinho é o combinador de descendente.
        let sawChild = false;
        while (k < list.length && (list[k].type === 'whitespace' || (list[k].type === 'delim' && (list[k] as any).value === '>'))) {
          if (list[k].type === 'delim') {
            if (sawChild) return null;
            sawChild = true;
          }
          k++;
        }
        compounds.push(compound);
        compound = null;
        combinator = sawChild ? '>' : ' ';
        continue;
      }
      if (!compound) compound = { tag: null, ids: [], classes: [], combinator };
      if (t.type === 'ident' && compound.tag === null && !compound.ids.length && !compound.classes.length) {
        compound.tag = t.value.toLowerCase();
        k++;
      } else if (t.type === 'delim' && t.value === '*' && compound.tag === null && !compound.ids.length && !compound.classes.length) {
        compound.tag = '*';
        k++;
      } else if (t.type === 'hash' && t.id) {
        compound.ids.push(t.value);
        k++;
      } else if (t.type === 'delim' && t.value === '.' && list[k + 1]?.type === 'ident') {
        compound.classes.push((list[k + 1] as { value: string }).value);
        k += 2;
      } else {
        return null;
      }
    }
    if (!compound) return null;
    compounds.push(compound);
    const ids = compounds.reduce((n, c) => n + c.ids.length, 0);
    const classes = compounds.reduce((n, c) => n + c.classes.length, 0);
    const types = compounds.filter(c => c.tag !== null && c.tag !== '*').length;
    out.push({ compounds, specificity: [ids, classes, types] });
  }
  return out;
}

function matchesCompound(el: ElementNode, c: Compound): boolean {
  if (c.tag !== null && c.tag !== '*' && c.tag !== el.tag) return false;
  if (c.ids.some(id => el.attrs.id !== id)) return false;
  const classes = (el.attrs.class ?? '').split(/[ \t\n\f]+/);
  return c.classes.every(name => classes.includes(name));
}

// en: From right to left: the last compound must match the element itself. A descendant
// en: combinator may skip ancestors, so a failure further left tries the next ancestor.
// pt: Da direita para a esquerda: o último composto tem de casar com o próprio elemento. Um
// pt: combinador de descendente pode pular ancestrais, então uma falha mais à esquerda tenta o
// pt: próximo ancestral.
function matches(el: ElementNode, selector: Selector): boolean {
  const go = (node: ElementNode, k: number): boolean => {
    const c = selector.compounds[k];
    if (!matchesCompound(node, c)) return false;
    if (k === 0) return true;
    let parent = node.parent;
    if (c.combinator === '>') return parent?.kind === 'element' ? go(parent, k - 1) : false;
    while (parent?.kind === 'element') {
      if (go(parent, k - 1)) return true;
      parent = parent.parent;
    }
    return false;
  };
  return go(el, selector.compounds.length - 1);
}

/* ---------- Checkpoint 5 ---------- */

const SIDES = ['top', 'right', 'bottom', 'left'] as const;

// en: The value of each property that wins the cascade: origin and importance first, then
// en: specificity, then the order in the sheet. The style attribute counts as its own origin.
// en: P has the pieces in use, so the selectors and the parser are the student's when they exist.
// pt: O valor de cada propriedade que vence a cascata: primeiro origem e importância,
// pt: depois especificidade, depois a ordem na folha. O atributo style conta como uma origem própria.
// pt: P tem as peças em uso, e assim os seletores e o parser são os do aluno quando existem.
function cascade(el: ElementNode, sheets: StyleSheet[], P: TestPieces): Record<string, CssToken[]> {
  type Candidate = { decl: Declaration; rank: number; specificity: [number, number, number]; order: number };
  const candidates: Candidate[] = [];
  let order = 0;
  // en: The style attribute beats the author's sheets at the same importance; !important turns the
  // en: order of the origins around, so the browser's important declarations are the strongest.
  // pt: O atributo style vence as folhas do autor com a mesma importância; o !important inverte a
  // pt: ordem das origens, e as declarações importantes do navegador ficam as mais fortes.
  const rankOf = (origin: Origin, important: boolean) => {
    const normal = origin === 'agent' ? 1 : origin === 'author' ? 2 : 3;
    return important ? (origin === 'agent' ? 6 : normal + 2) : normal;
  };
  const add = (decls: Declaration[], origin: Origin, specificity: [number, number, number]) => {
    for (const decl of decls) {
      for (const [name, value] of expandShorthand(decl.name, decl.value)) {
        candidates.push({ decl: { name, value, important: decl.important }, rank: rankOf(origin, decl.important), specificity, order: order++ });
      }
    }
  };
  for (const sheet of sheets) {
    for (const rule of sheet.rules) {
      const selectors = P.parseSelectors(rule.prelude);
      if (!selectors) continue;
      const hits = selectors.filter(s => P.matches(el, s));
      if (!hits.length) continue;
      // en: In a list, the most specific selector that matched counts.
      // pt: Numa lista, conta o seletor mais específico que casou.
      const best = hits.map(s => s.specificity).sort((a, b) => b[0] - a[0] || b[1] - a[1] || b[2] - a[2])[0];
      add(rule.declarations, sheet.origin, best);
    }
  }
  if (el.attrs.style !== undefined) {
    const inline = P.parseStylesheet(`x{${el.attrs.style}}`)[0];
    if (inline) add(inline.declarations, 'inline', [0, 0, 0]);
  }
  candidates.sort((a, b) =>
    a.rank - b.rank || a.specificity[0] - b.specificity[0] || a.specificity[1] - b.specificity[1] ||
    a.specificity[2] - b.specificity[2] || a.order - b.order);
  const declared: Record<string, CssToken[]> = {};
  for (const c of candidates) {
    // en: A value the property does not accept is ignored, so a lower declaration still counts.
    // pt: Um valor que a propriedade não aceita é ignorado, e uma declaração de baixo ainda vale.
    if (valid(c.decl.name, c.decl.value)) declared[c.decl.name] = c.decl.value;
  }
  return declared;
}

// en: Shorthands become their longhands. margin: 1px 2px is top and bottom 1px, sides 2px.
// pt: Atalhos viram as propriedades longas. margin: 1px 2px é cima e baixo 1px, lados 2px.
function expandShorthand(name: string, value: CssToken[]): [string, CssToken[]][] {
  const words = value.filter(t => t.type !== 'whitespace');
  // en: inherit and initial go alone and reach every longhand; next to other words, or with one word
  // en: the longhand does not take, the whole shorthand is not valid.
  // pt: inherit e initial vêm sozinhos e chegam a todas as propriedades longas; junto de outras
  // pt: palavras, ou com uma palavra que a propriedade longa não aceita, o atalho inteiro é inválido.
  const wide = words.some(t => t.type === 'ident' && ['inherit', 'initial'].includes(t.value.toLowerCase()));
  if (wide && words.length > 1) return [];
  const four = (prefix: string, suffix = '') => {
    if (words.length < 1 || words.length > 4 || !words.every(w => valid(`${prefix}-top${suffix}`, [w]))) return [];
    const [a, b = a, c = a, d = b] = words;
    return SIDES.map((side, k) => [`${prefix}-${side}${suffix}`, [[a, b, c, d][k]]] as [string, CssToken[]]);
  };
  if (name === 'margin' || name === 'padding') return four(name);
  if (name === 'border-width') return four('border', '-width');
  if (name === 'border-style') return four('border', '-style');
  if (name === 'border-color') return four('border', '-color');
  if (name === 'border' || SIDES.some(s => name === `border-${s}`)) {
    // en: border: width style color, in any order, each optional; what is missing goes back to its
    // en: initial value (medium is 3px, none, currentcolor).
    // pt: border: largura estilo cor, em qualquer ordem, cada um opcional; o que falta volta ao
    // pt: valor inicial (medium é 3px, none, currentcolor).
    let width: CssToken = { type: 'ident', value: 'medium' };
    let style: CssToken = { type: 'ident', value: 'none' };
    let color: CssToken = { type: 'ident', value: 'currentcolor' };
    if (wide) width = style = color = words[0];
    else for (const w of words) {
      if (valid('border-top-width', [w])) width = w;
      else if (valid('border-top-style', [w])) style = w;
      else if (valid('border-top-color', [w])) color = w;
      else return [];
    }
    const sides = name === 'border' ? SIDES : [name.slice(7) as (typeof SIDES)[number]];
    return sides.flatMap(s => [[`border-${s}-width`, [width]], [`border-${s}-style`, [style]], [`border-${s}-color`, [color]]] as [string, CssToken[]][]);
  }
  if (name === 'font') {
    // en: font: [style] [weight] size[/line-height] family. Everything left out goes back to normal.
    // pt: font: [estilo] [peso] tamanho[/altura da linha] família. O que falta volta a normal.
    const out: [string, CssToken[]][] = [
      ['font-style', [{ type: 'ident', value: 'normal' }]],
      ['font-weight', [{ type: 'ident', value: 'normal' }]],
      ['line-height', [{ type: 'ident', value: 'normal' }]],
    ];
    if (wide) return ['font-style', 'font-weight', 'line-height', 'font-size', 'font-family'].map(n => [n, words]);
    let k = 0;
    while (k < words.length && !valid('font-size', [words[k]])) {
      const w = words[k++];
      if (valid('font-style', [w]) && (w as any).value !== 'normal') out[0] = ['font-style', [w]];
      else if (valid('font-weight', [w])) out[1] = ['font-weight', [w]];
      else if (!(w.type === 'ident' && w.value === 'normal')) return [];
    }
    if (k >= words.length) return [];
    out.push(['font-size', [words[k++]]]);
    if (words[k]?.type === 'delim' && (words[k] as any).value === '/') {
      out[2] = ['line-height', [words[k + 1]]];
      k += 2;
    }
    const family = value.slice(value.indexOf(words[k]));
    if (!family.length || words[k] === undefined) return [];
    out.push(['font-family', family]);
    return out;
  }
  return [[name, value]];
}

const LENGTH_PROPERTIES = new Set([
  ...SIDES.map(s => `margin-${s}`), ...SIDES.map(s => `padding-${s}`), ...SIDES.map(s => `border-${s}-width`),
  'width', 'height', 'font-size', 'line-height',
]);

function valid(name: string, value: CssToken[]): boolean {
  const words = value.filter(t => t.type !== 'whitespace');
  const one = words.length === 1 ? words[0] : null;
  const keyword = one?.type === 'ident' ? one.value.toLowerCase() : null;
  if (keyword === 'inherit' || keyword === 'initial') return true;
  if (name === 'font-family') return words.length > 0;
  if (!one) return false;
  if (name === 'display') return keyword === 'block' || keyword === 'inline' || keyword === 'none';
  if (name.endsWith('-style') && name.startsWith('border')) return keyword === 'none' || keyword === 'solid';
  if (name.endsWith('-color') || name === 'color') return parseColor([one]) !== undefined;
  if (name === 'font-style') return keyword === 'normal' || keyword === 'italic';
  if (name === 'font-weight') return ['normal', 'bold', 'bolder'].includes(keyword!) || (one.type === 'number' && (one.value === 400 || one.value === 700));
  if (name === 'text-align') return keyword === 'left' || keyword === 'right' || keyword === 'center';
  if (!LENGTH_PROPERTIES.has(name)) return false;
  if (name.startsWith('margin') || name === 'width' || name === 'height') if (keyword === 'auto') return true;
  if (name.startsWith('border') && (keyword === 'thin' || keyword === 'medium' || keyword === 'thick')) return true;
  if (name === 'line-height' && (keyword === 'normal' || (one.type === 'number' && one.value >= 0))) return true;
  if (one.type === 'number') return one.value === 0;
  if (one.type === 'percentage') return name === 'width' || name === 'font-size' || name === 'line-height';
  if (one.type === 'dimension') return ['px', 'em'].includes(one.unit.toLowerCase()) && (one.value >= 0 || name.startsWith('margin'));
  return false;
}

// en: The computed style: each declared value turned into pixels, colors and keywords, and the
// en: inherited properties taken from the parent when nothing was declared.
// pt: O estilo computado: cada valor declarado vira pixels, cores e palavras-chave, e as
// pt: propriedades herdadas vêm do pai quando nada foi declarado.
function computeStyle(el: ElementNode, sheets: StyleSheet[], parent: Style, P: TestPieces): Style {
  const declared = P.cascade(el, sheets, P);
  const style: Style = { ...INITIAL_STYLE };
  for (const name of INHERITED) (style as any)[name] = (parent as any)[name];
  const keywordOf = (v: CssToken[]) => {
    const w = v.filter(t => t.type !== 'whitespace');
    return w.length === 1 && w[0].type === 'ident' ? w[0].value.toLowerCase() : null;
  };
  for (const [name, value] of Object.entries(declared)) {
    const k = keywordOf(value);
    if (k === 'inherit') (style as any)[name] = (parent as any)[name];
    else if (k === 'initial') (style as any)[name] = (INITIAL_STYLE as any)[name];
  }
  const get = (name: string) => {
    const v = declared[name];
    const k = v ? keywordOf(v) : null;
    return k === 'inherit' || k === 'initial' ? undefined : v?.find(t => t.type !== 'whitespace');
  };

  // en: font-size first: em in every other property is relative to it.
  // pt: font-size primeiro: o em de todas as outras propriedades é relativo a ele.
  const size = get('font-size');
  if (size?.type === 'dimension') style['font-size'] = size.unit.toLowerCase() === 'em' ? size.value * parent['font-size'] : size.value;
  else if (size?.type === 'percentage') style['font-size'] = (size.value / 100) * parent['font-size'];
  else if (size?.type === 'number') style['font-size'] = 0;
  const em = style['font-size'];
  const length = (t: CssToken): number => {
    if (t.type === 'dimension') return layoutUnit(t.unit.toLowerCase() === 'em' ? t.value * em : t.value);
    return 0;
  };

  const inherits = (name: string) => !!declared[name] && keywordOf(declared[name]) === 'inherit';

  const display = get('display');
  if (display?.type === 'ident') style.display = display.value.toLowerCase() as Style['display'];
  const color = get('color');
  if (color) style.color = parseColor([color]) ?? parent.color;
  const background = get('background-color');
  if (background) style['background-color'] = parseColor([background]) ?? style.color;
  for (const side of SIDES) {
    const margin = get(`margin-${side}`);
    if (margin) style[`margin-${side}`] = margin.type === 'ident' ? 'auto' : length(margin);
    const padding = get(`padding-${side}`);
    if (padding) style[`padding-${side}`] = length(padding);
    const borderStyle = get(`border-${side}-style`);
    if (borderStyle?.type === 'ident') style[`border-${side}-style`] = borderStyle.value.toLowerCase() as 'none' | 'solid';
    const width = get(`border-${side}-width`);
    if (width) {
      const named: Record<string, number> = { thin: 1, medium: 3, thick: 5 };
      style[`border-${side}-width`] = width.type === 'ident' ? named[width.value.toLowerCase()] : length(width);
    } else if (!inherits(`border-${side}-width`)) {
      style[`border-${side}-width`] = 3;
    }
    // en: A border without a style has no width, whatever was declared.
    // pt: Uma borda sem estilo não tem largura, seja qual for a declarada.
    if (style[`border-${side}-style`] === 'none') style[`border-${side}-width`] = 0;
    const borderColor = get(`border-${side}-color`);
    if (!inherits(`border-${side}-color`)) style[`border-${side}-color`] = (borderColor && parseColor([borderColor])) || style.color;
  }
  for (const name of ['width', 'height'] as const) {
    const v = get(name);
    if (!v) continue;
    if (v.type === 'ident') style[name] = 'auto';
    else if (v.type === 'percentage' && name === 'width') style.width = `${v.value}%`;
    else style[name] = length(v);
  }
  const family = declared['font-family'];
  if (family && keywordOf(family) !== 'inherit' && keywordOf(family) !== 'initial') {
    // en: The first family in the list that this browser has.
    // pt: A primeira família da lista que este navegador tem.
    const names = cssText(family).split(',').map(s => s.trim().replace(/^["']|["']$/g, ''));
    const found = names.map(n => GENERIC_FAMILIES[n.toLowerCase()] ?? FONT_FAMILIES.find(f => f.toLowerCase() === n.toLowerCase())).find(Boolean);
    style['font-family'] = found ?? 'Times';
  }
  const weight = get('font-weight');
  if (weight) {
    // en: bolder is relative to the parent: normal becomes bold, and bold becomes 900.
    // pt: bolder é relativo ao pai: normal vira negrito, e negrito vira 900.
    const k = weight.type === 'ident' ? weight.value.toLowerCase() : String((weight as any).value);
    style['font-weight'] = k === 'bolder' ? (parent['font-weight'] < 600 ? 700 : 900) : k === 'bold' || k === '700' ? 700 : 400;
  }
  const fontStyle = get('font-style');
  if (fontStyle?.type === 'ident') style['font-style'] = fontStyle.value.toLowerCase() as 'normal' | 'italic';
  const lineHeight = get('line-height');
  if (lineHeight) {
    // en: A plain number is inherited as a number and multiplied by each element's own font size;
    // en: px, em and % become pixels here and are inherited as pixels. Unlike other lengths, they
    // en: are not cut to 1/64: the leading is split from the exact value.
    // pt: Um número puro é herdado como número e multiplicado pelo tamanho da fonte de cada
    // pt: elemento; px, em e % viram pixels aqui e são herdados como pixels. Ao contrário dos
    // pt: outros comprimentos, eles não são cortados em 1/64: a entrelinha é dividida a partir do
    // pt: valor exato.
    if (lineHeight.type === 'ident') style['line-height'] = 'normal';
    else if (lineHeight.type === 'number') style['line-height'] = { factor: lineHeight.value };
    else if (lineHeight.type === 'percentage') style['line-height'] = f32((lineHeight.value / 100) * em);
    else if (lineHeight.type === 'dimension') style['line-height'] = f32(lineHeight.unit.toLowerCase() === 'em' ? lineHeight.value * em : lineHeight.value);
  }
  const align = get('text-align');
  if (align?.type === 'ident') style['text-align'] = align.value.toLowerCase() as Style['text-align'];
  return style;
}

/* ---------- Checkpoint 6 ---------- */

function buildBoxes(el: ElementNode, styleOf: (el: ElementNode) => Style): Box {
  const make = (node: ElementNode): Box | null => {
    const style = styleOf(node);
    if (style.display === 'none') return null;
    if (node.tag === 'br') return newBox('break', node, style);
    const box = newBox(style.display === 'block' ? 'block' : 'inline', node, style);
    for (const child of node.children) {
      if (child.kind === 'element') {
        const kid = make(child);
        if (kid) box.children.push(kid);
      } else if (child.kind === 'text') {
        // en: Every run of spaces, tabs and newlines becomes one space. Not the form feed: for
        // en: CSS it is a character like any other, and WebKit draws it with a width of its own.
        // pt: Toda sequência de espaços, tabulações e quebras de linha vira um espaço. O form feed
        // pt: não: para o CSS ele é um caractere como outro qualquer, e o WebKit o desenha com
        // pt: largura própria.
        const text = child.data.replace(/[ \t\n]+/g, ' ');
        const kid = newBox('text', child, style);
        kid.text = text;
        box.children.push(kid);
      }
    }
    return box;
  };
  const root = make(el)!;
  const fix = (box: Box) => {
    box.children.forEach(fix);
    if (box.kind !== 'block') return;
    const blocks = box.children.some(c => c.kind === 'block');
    if (blocks) {
      // en: Blocks and inline content side by side: each run of inline content goes into an
      // en: anonymous block, and a run that is only spaces disappears.
      // pt: Blocos e conteúdo em linha lado a lado: cada sequência de conteúdo em linha vai para um
      // pt: bloco anônimo, e uma sequência só de espaços desaparece.
      const out: Box[] = [];
      let run: Box[] = [];
      const flush = () => {
        if (run.some(hasContent)) {
          const anonymous = newBox('anonymous', null, anonymousStyle(box.style));
          anonymous.children = run;
          collapseSpaces(anonymous);
          out.push(anonymous);
        }
        run = [];
      };
      for (const child of box.children) {
        if (child.kind === 'block') {
          flush();
          out.push(child);
        } else {
          run.push(child);
        }
      }
      flush();
      box.children = out;
    } else {
      collapseSpaces(box);
    }
  };
  fix(root);
  return root;
}

function anonymousStyle(parent: Style): Style {
  const style: Style = { ...INITIAL_STYLE, display: 'block' };
  for (const name of INHERITED) (style as any)[name] = (parent as any)[name];
  return style;
}

function hasContent(box: Box): boolean {
  if (box.kind === 'text') return /[^ ]/.test(box.text ?? '');
  if (box.kind === 'break') return true;
  return box.children.some(hasContent);
}

// en: Inside one block of text, a space right after another space goes away, even when the two
// en: are in different elements, and so do the spaces at the start, at the end and after a <br>.
// pt: Dentro de um bloco de texto, um espaço logo depois de outro vai embora, mesmo quando os dois
// pt: estão em elementos diferentes, e também os espaços do começo, do fim e depois de um <br>.
function collapseSpaces(block: Box): void {
  const texts: Box[] = [];
  const walk = (box: Box) => {
    if (box.kind === 'text' || box.kind === 'break') texts.push(box);
    else box.children.forEach(walk);
  };
  block.children.forEach(walk);
  let afterSpace = true;
  for (const box of texts) {
    if (box.kind === 'break') {
      afterSpace = true;
      continue;
    }
    if (afterSpace) box.text = box.text!.replace(/^ /, '');
    if (box.text) afterSpace = box.text.endsWith(' ');
  }
  for (let k = texts.length - 1; k >= 0; k--) {
    const box = texts[k];
    if (box.kind === 'break') continue;
    box.text = box.text!.replace(/ $/, '');
    if (box.text) break;
  }
  // en: Spaces before a <br> go away too.
  // pt: Espaços antes de um <br> também vão embora.
  for (let k = 1; k < texts.length; k++) {
    if (texts[k].kind !== 'break') continue;
    for (let j = k - 1; j >= 0 && texts[j].kind === 'text'; j--) {
      texts[j].text = texts[j].text!.replace(/ $/, '');
      if (texts[j].text) break;
    }
  }
  const prune = (box: Box) => {
    box.children = box.children.filter(c => c.kind !== 'text' || c.text);
    box.children.forEach(prune);
  };
  prune(block);
}

/* ---------- Checkpoint 7 ---------- */

type Margins = { positive: number; negative: number };

// en: Margins that touch collapse into one: the largest positive one plus the most negative one.
// pt: Margens que se tocam colapsam numa só: a maior positiva mais a mais negativa.
function joinMargins(a: Margins, value: number): Margins {
  return { positive: Math.max(a.positive, value), negative: Math.min(a.negative, value) };
}

function marginOf(m: Margins): number {
  return m.positive + m.negative;
}

const NO_MARGIN: Margins = { positive: 0, negative: 0 };

function isRoot(box: Box): boolean {
  return box.node?.kind === 'element' && box.node.tag === 'html';
}

function edge(box: Box, side: 'top' | 'bottom'): number {
  return box.style[`border-${side}-width`] + box.style[`padding-${side}`];
}

function marginValue(box: Box, side: 'top' | 'bottom'): number {
  const m = box.style[`margin-${side}`];
  return m === 'auto' ? 0 : m;
}

function holdsText(box: Box): boolean {
  return box.children.length > 0 && box.children.every(c => c.kind !== 'block' && c.kind !== 'anonymous');
}

// en: Whether a block of text has something to put on a line: a text or a <br>. Empty elements, as
// en: in <p><b></b></p>, make none.
// pt: Se um bloco de texto tem algo para pôr numa linha: um texto ou um <br>. Elementos vazios, como
// pt: em <p><b></b></p>, não fazem linha nenhuma.
function hasLines(box: Box): boolean {
  return box.children.some(c => c.kind === 'text' || c.kind === 'break' || hasLines(c));
}

// en: A block that has nothing in it, no border and no padding lets the margins above and below
// en: it touch: they collapse through it.
// pt: Um bloco sem nada dentro, sem borda e sem preenchimento deixa as margens de cima e de baixo
// pt: dele se tocarem: elas colapsam através dele.
function isEmptyBlock(box: Box): boolean {
  if (edge(box, 'top') || edge(box, 'bottom')) return false;
  if (box.style.height !== 'auto' && box.style.height !== 0) return false;
  if (holdsText(box)) return !hasLines(box);
  return box.children.every(isEmptyBlock);
}

function collapsesWithChildren(box: Box, side: 'top' | 'bottom'): boolean {
  if (isRoot(box) || edge(box, side) || holdsText(box)) return false;
  return side === 'top' || box.style.height === 'auto';
}

// en: The margin above a block, with the margins of its first children that touch it.
// pt: A margem acima de um bloco, com as dos primeiros filhos que encostam nela.
function marginBefore(box: Box): Margins {
  let m = joinMargins(NO_MARGIN, marginValue(box, 'top'));
  if (!collapsesWithChildren(box, 'top')) return m;
  for (const child of box.children) {
    const inner = marginBefore(child);
    m = joinMargins(joinMargins(m, inner.positive), inner.negative);
    if (!isEmptyBlock(child)) break;
    const after = marginAfter(child);
    m = joinMargins(joinMargins(m, after.positive), after.negative);
  }
  return m;
}

function marginAfter(box: Box): Margins {
  let m = joinMargins(NO_MARGIN, marginValue(box, 'bottom'));
  if (!collapsesWithChildren(box, 'bottom')) return m;
  for (let k = box.children.length - 1; k >= 0; k--) {
    const child = box.children[k];
    const inner = marginAfter(child);
    m = joinMargins(joinMargins(m, inner.positive), inner.negative);
    if (!isEmptyBlock(child)) break;
    const before = marginBefore(child);
    m = joinMargins(joinMargins(m, before.positive), before.negative);
  }
  return m;
}

// en: Lays out a block whose top border edge goes at `at.y`, inside a containing block that
// en: starts at `at.x` and is `at.width` wide.
// pt: Faz o layout de um bloco cuja borda de cima fica em `at.y`, dentro de um bloco que o contém
// pt: e começa em `at.x`, com `at.width` de largura.
function layoutBlock(box: Box, at: { x: number; y: number; width: number }, P: TestPieces): void {
  const s = box.style;
  const sides = s['border-left-width'] + s['padding-left'] + s['padding-right'] + s['border-right-width'];
  let left = s['margin-left'];
  let right = s['margin-right'];
  let content: number;
  if (s.width === 'auto') {
    left = left === 'auto' ? 0 : left;
    right = right === 'auto' ? 0 : right;
    content = Math.max(0, at.width - left - right - sides);
  } else {
    content = typeof s.width === 'string' ? layoutUnit((parseFloat(s.width) / 100) * at.width) : s.width;
    const free = at.width - content - sides;
    // en: With a fixed width, auto margins share what is left, and both auto centers the block.
    // en: A box as wide as its container, or wider, leaves nothing to share: they are 0.
    // pt: Com largura fixa, margens auto dividem o que sobra, e as duas auto centralizam o bloco.
    // pt: Uma caixa da largura do contêiner, ou mais larga, não deixa sobra: elas valem 0.
    if (free <= 0) {
      left = left === 'auto' ? 0 : left;
      right = right === 'auto' ? 0 : right;
    } else if (left === 'auto' && right === 'auto') left = right = layoutUnit(free / 2);
    else if (left === 'auto') left = free - (right as number);
    else if (right === 'auto') right = free - left;
  }
  box.margin = { top: marginValue(box, 'top'), right: right as number, bottom: marginValue(box, 'bottom'), left: left as number };
  box.x = at.x + (left as number);
  box.y = at.y;
  box.width = content + sides;
  const contentX = box.x + s['border-left-width'] + s['padding-left'];
  const contentY = box.y + edge(box, 'top');
  let y = contentY;
  if (holdsText(box)) {
    y += P.layoutInline(box, contentX, contentY, content, P);
  } else {
    let pending = NO_MARGIN;
    let atTop = collapsesWithChildren(box, 'top');
    for (const child of box.children) {
      const before = marginBefore(child);
      if (isEmptyBlock(child)) {
        const joined = joinMargins(joinMargins(pending, before.positive), before.negative);
        layoutBlock(child, { x: contentX, y: atTop ? y : y + marginOf(joined), width: content }, P);
        if (!atTop) {
          const after = marginAfter(child);
          pending = joinMargins(joinMargins(joined, after.positive), after.negative);
        }
        continue;
      }
      if (!atTop) y += marginOf(joinMargins(joinMargins(pending, before.positive), before.negative));
      layoutBlock(child, { x: contentX, y, width: content }, P);
      y += child.height;
      pending = marginAfter(child);
      atTop = false;
    }
    if (!collapsesWithChildren(box, 'bottom') && !atTop) y += marginOf(pending);
  }
  const height = s.height === 'auto' ? y - contentY : s.height;
  box.height = edge(box, 'top') + height + edge(box, 'bottom');
}

/* ---------- Checkpoint 8 ---------- */

type Run = { text: string; box: Box; font: Font } | { break: true; box: Box };

// en: Words become items with the space that follows them, which is how WebKit measures them:
// en: the kerning between the last letter and the space counts, the one after the space does not.
// en: When that space hangs at the end of a line, only the width of the space itself leaves, and
// en: the kerning stays.
// pt: As palavras viram itens com o espaço que vem depois delas, que é como o WebKit mede: o
// pt: kerning entre a última letra e o espaço conta, o de depois do espaço não. Quando esse
// pt: espaço fica pendurado no fim de uma linha, só a largura do próprio espaço sai, e o kerning
// pt: fica.
function breakLines(runs: Run[], width: number): Line[] {
  type Piece = { text: string; box: Box; width: number; space: number; breakAfter: boolean };
  const units: Piece[][] = [];
  let unit: Piece[] = [];
  const lines: Line[] = [];
  const forced: number[] = [];
  for (const run of runs) {
    if ('break' in run) {
      if (unit.length) units.push(unit);
      unit = [];
      forced.push(units.length);
      continue;
    }
    // en: Break opportunities: after a space, and after a hyphen when a letter or another hyphen
    // en: comes next.
    // pt: Oportunidades de quebra: depois de um espaço, e depois de um hífen quando vem uma letra
    // pt: ou outro hífen.
    const parts = run.text.match(/[^ -]*-(?=[-A-Za-z\u00c0-\u00ff])|[^ ]* ?/g)!.filter(Boolean);
    for (const part of parts) {
      const piece: Piece = {
        text: part, box: run.box, width: measureText(part, run.font),
        space: part.endsWith(' ') ? measureText(' ', run.font) : 0,
        breakAfter: part.endsWith(' ') || part.endsWith('-'),
      };
      unit.push(piece);
      if (piece.breakAfter) {
        units.push(unit);
        unit = [];
      }
    }
  }
  if (unit.length) units.push(unit);
  let current: Piece[] = [];
  let used = 0;
  const close = () => {
    let x = 0;
    const items = current.map(p => {
      const item = { text: p.text, box: p.box, x, width: p.width };
      x += p.width;
      return item;
    });
    const last = current[current.length - 1];
    lines.push({ items, width: x - (last ? last.space : 0) });
    current = [];
    used = 0;
  };
  units.forEach((u, k) => {
    while (forced.length && forced[0] === k) {
      forced.shift();
      close();
    }
    const unitWidth = u.reduce((w, p) => w + p.width, 0);
    const trailing = u[u.length - 1].space;
    // en: Does it fit? The hanging space at the end does not count, and the width is cut to
    // en: 1/64 px, like any length, before comparing.
    // pt: Cabe? O espaço pendurado no fim não conta, e a largura é cortada em 1/64 px, como
    // pt: qualquer comprimento, antes de comparar.
    if (current.length && layoutUnit(used + unitWidth - trailing) > width) close();
    // en: A space at the start of a line goes away.
    // pt: Um espaço no começo de uma linha vai embora.
    if (!current.length && u.length === 1 && u[0].text === ' ') return;
    current.push(...u);
    used += unitWidth;
  });
  while (forced.length) {
    forced.shift();
    close();
  }
  if (current.length) close();
  return lines;
}

/* ---------- Checkpoint 9 ---------- */

function lineHeightOf(style: Style): number {
  const lh = style['line-height'];
  if (lh === 'normal') return fontMetrics(fontOf(style)).lineSpacing;
  if (typeof lh === 'number') return lh;
  // en: A bare number multiplies the font size already cut to 1/64 of a pixel.
  // pt: Um número puro multiplica o tamanho da fonte já cortado em 1/64 de pixel.
  return layoutUnit(layoutUnit(style['font-size']) * lh.factor);
}

// en: How far a box of this style reaches above and below the baseline: the font's ascent and
// en: descent, plus half of the leading (line-height minus the font's height) on each side.
// pt: Até onde uma caixa deste estilo vai acima e abaixo da linha de base: o ascendente e o
// pt: descendente da fonte, mais metade da entrelinha (line-height menos a altura da fonte) de
// pt: cada lado.
function verticalExtent(style: Style): { above: number; below: number } {
  const m = fontMetrics(fontOf(style));
  const half = f32(f32(lineHeightOf(style) - f32(m.ascent + m.descent)) / 2);
  return { above: f32(m.ascent + half), below: f32(m.descent + half) };
}

function layoutInline(block: Box, x: number, y: number, width: number, P: TestPieces): number {
  const runs: Run[] = [];
  const parents = new Map<Box, Box[]>();
  const walk = (box: Box, chain: Box[]) => {
    for (const child of box.children) {
      if (child.kind === 'text') {
        runs.push({ text: child.text!, box: child, font: fontOf(child.style) });
        parents.set(child, chain);
      } else if (child.kind === 'break') {
        runs.push({ break: true, box: child });
        parents.set(child, chain);
      } else {
        walk(child, [...chain, child]);
      }
    }
  };
  walk(block, []);
  const lines = P.breakLines(runs, width);
  const strut = verticalExtent(block.style);
  block.lines = [];
  // en: Lines are stacked at exact (float32) positions inside the block; only the block's total
  // en: height is cut to 1/64 px.
  // pt: As linhas se empilham em posições exatas (float32) dentro do bloco; só a altura total do
  // pt: bloco é cortada em 1/64 px.
  let stacked = 0;
  for (const line of lines) {
    const top = y + stacked;
    // en: The line is as tall as the strut (the block's own font) and every piece of text on it.
    // pt: A linha é tão alta quanto o strut (a fonte do próprio bloco) e cada texto que há nela.
    let above = strut.above;
    let below = strut.below;
    for (const item of line.items) {
      const e = verticalExtent(item.box.style);
      above = Math.max(above, e.above);
      below = Math.max(below, e.below);
    }
    // en: A line wider than the box overflows to the right, whatever the alignment.
    // pt: Uma linha mais larga que a caixa transborda para a direita, seja qual for o alinhamento.
    const align = block.style['text-align'];
    const free = Math.max(0, width - line.width);
    const offset = align === 'right' ? free : align === 'center' ? layoutUnit(free / 2) : 0;
    const baseline = top + above;
    const fragments: Fragment[] = line.items.map(item => ({
      text: item.text, box: item.box, x: x + offset + item.x, width: item.width, baseline,
      font: fontOf(item.box.style), color: item.box.style.color,
    }));
    // en: The space that hangs at the end of the line belongs to no box: it is not drawn, not
    // en: clicked and widens nothing.
    // pt: O espaço pendurado no fim da linha não pertence a caixa nenhuma: não é desenhado, não
    // pt: é clicado e não alarga nada.
    const last = fragments[fragments.length - 1];
    if (last && last.text.endsWith(' ')) {
      last.width -= measureText(' ', last.font);
      last.text = last.text.slice(0, -1);
      if (!last.text) fragments.pop();
    }
    // en: Each inline element covers its text on the line, as tall as its own font.
    // pt: Cada elemento em linha cobre o seu texto na linha, com a altura da própria fonte.
    const inlines: InlineRect[] = [];
    for (const f of fragments) {
      for (const owner of parents.get(f.box) ?? []) {
        const m = fontMetrics(fontOf(owner.style));
        const rect = inlines.find(r => r.box === owner);
        if (rect) rect.width = f.x + f.width - rect.x;
        else inlines.push({ box: owner, x: f.x, y: baseline - m.ascent, width: f.width, height: m.ascent + m.descent });
      }
    }
    const height = f32(above + below);
    block.lines.push({ x: x + offset, y: top, width: line.width, height, baseline, fragments, inlines });
    stacked = f32(stacked + height);
  }
  return layoutUnit(stacked);
}

/* ---------- Checkpoint 10 ---------- */

// en: What to draw, in order, in two passes over the blocks: first the background and the borders
// en: of each one, then, line by line, the inline backgrounds and the text. Later items cover
// en: earlier ones.
// pt: O que desenhar, em ordem, em duas passadas pelos blocos: primeiro o fundo e as bordas de
// pt: cada um, depois, linha por linha, os fundos dos elementos em linha e o texto. Um item de
// pt: depois cobre os de antes.
function paint(root: Box): DisplayItem[] {
  const out: DisplayItem[] = [];
  const visible = (c: Color) => c[3] > 0;
  const blocks: Box[] = [];
  const collect = (box: Box) => {
    blocks.push(box);
    box.children.forEach(child => { if (child.kind === 'block' || child.kind === 'anonymous') collect(child); });
  };
  collect(root);
  // en: First every block's background and borders, in tree order...
  // pt: Primeiro o fundo e as bordas de todos os blocos, na ordem da árvore...
  for (const box of blocks) {
    const s = box.style;
    if (visible(s['background-color'])) {
      out.push({ type: 'rect', x: box.x, y: box.y, width: box.width, height: box.height, color: s['background-color'] });
    }
    const top = s['border-top-width'];
    const right = s['border-right-width'];
    const bottom = s['border-bottom-width'];
    const left = s['border-left-width'];
    const sides: [number, number, number, number, number, Color][] = [
      [top, box.x, box.y, box.width, top, s['border-top-color']],
      [bottom, box.x, box.y + box.height - bottom, box.width, bottom, s['border-bottom-color']],
      [left, box.x, box.y + top, left, box.height - top - bottom, s['border-left-color']],
      [right, box.x + box.width - right, box.y + top, right, box.height - top - bottom, s['border-right-color']],
    ];
    for (const [w, x, y, width, height, color] of sides) {
      if (w > 0 && visible(color)) out.push({ type: 'rect', x, y, width, height, color });
    }
  }
  // en: ...then the lines of every block: text is never covered by the background of a block
  // en: that comes later.
  // pt: ...depois as linhas de todos os blocos: o texto nunca fica coberto pelo fundo de um bloco
  // pt: que vem depois.
  for (const box of blocks) {
    for (const line of box.lines) {
      for (const r of line.inlines) {
        const bg = r.box.style['background-color'];
        if (visible(bg)) out.push({ type: 'rect', x: r.x, y: r.y, width: r.width, height: r.height, color: bg });
      }
      for (const f of line.fragments) {
        if (visible(f.color)) out.push({ type: 'text', x: f.x, y: f.baseline, text: f.text, font: f.font, color: f.color });
      }
    }
  }
  return out;
}

/* ---------- Checkpoint 11 ---------- */

// en: The element under a point: the opposite of the paint order, so what is drawn on top wins.
// en: Text belongs to the element that holds it; an anonymous block to the block around it.
// pt: O elemento sob um ponto: na ordem inversa da pintura, para vencer o que está desenhado por
// pt: cima. O texto pertence ao elemento que o contém; um bloco anônimo, ao bloco em volta dele.
function hitTest(root: Box, x: number, y: number): ElementNode | null {
  // en: A click is a whole pixel, the square from (x, y) to (x + 1, y + 1): it hits anything that
  // en: square touches, even a box that starts in the middle of the pixel.
  // pt: Um clique é um pixel inteiro, o quadrado de (x, y) a (x + 1, y + 1): ele atinge o que esse
  // pt: quadrado tocar, até uma caixa que começa no meio do pixel.
  const inside = (r: { x: number; y: number; width: number; height: number }) =>
    r.x < x + 1 && x < r.x + r.width && r.y < y + 1 && y < r.y + r.height;
  const blocks: { box: Box; element: ElementNode | null }[] = [];
  const collect = (box: Box, owner: ElementNode | null) => {
    const element = box.node?.kind === 'element' ? box.node : owner;
    blocks.push({ box, element });
    box.children.forEach(child => { if (child.kind === 'block' || child.kind === 'anonymous') collect(child, element); });
  };
  collect(root, null);
  // en: The text first, since it is painted above every background, then the blocks.
  // pt: O texto primeiro, porque é pintado acima de todos os fundos, depois os blocos.
  for (let b = blocks.length - 1; b >= 0; b--) {
    const { box, element } = blocks[b];
    for (let l = box.lines.length - 1; l >= 0; l--) {
      const line = box.lines[l];
      for (let k = line.fragments.length - 1; k >= 0; k--) {
        const f = line.fragments[k];
        // en: Text is hit over the height of its own font, which can stick out of the line.
        // pt: O texto é atingido na altura da sua própria fonte, que pode sair da linha.
        const m = fontMetrics(f.font);
        if (inside({ x: f.x, y: f.baseline - m.ascent, width: f.width, height: m.ascent + m.descent })) {
          const holder = f.box.node?.parent;
          return holder?.kind === 'element' ? holder : element;
        }
      }
    }
  }
  // en: An empty box covers no pixel. Below or beside everything, the click lands on the root.
  // pt: Uma caixa vazia não cobre pixel nenhum. Abaixo ou ao lado de tudo, o clique cai na raiz.
  for (let b = blocks.length - 1; b >= 0; b--) {
    const box = blocks[b].box;
    if (box.width > 0 && box.height > 0 && inside(box)) return blocks[b].element;
  }
  return root.node?.kind === 'element' ? root.node : null;
}

function linkAt(node: ElementNode | null): string | null {
  for (let el: ParentNode | null = node; el && el.kind === 'element'; el = el.parent) {
    if (el.tag === 'a' && el.attrs.href !== undefined) return el.attrs.href;
  }
  return null;
}

/* ---------- Checkpoint 12 ---------- */

type URLRecord = { scheme: string; host: string; port: number | null; path: string[]; query: string | null; fragment: string | null };

const DEFAULT_PORTS: Record<string, number> = { http: 80, https: 443 };

// en: Only http and https, the schemes of the pocket site, with no username, password or IPv6.
// pt: Só http e https, os esquemas do site de bolso, sem usuário, senha nem IPv6.
function parseURL(input: string, base: URLRecord | null = null): URLRecord | null {
  let rest = input.replace(/^[\u0000-\u0020]+|[\u0000-\u0020]+$/g, '').replace(/[\t\n\r]/g, '');
  const encode = (s: string, extra: RegExp) =>
    Array.from(s).map(c => (c.charCodeAt(0) < 0x21 || c.charCodeAt(0) > 0x7e || extra.test(c) ? utf8Percent(c) : c)).join('');
  let fragment: string | null = null;
  const hash = rest.indexOf('#');
  if (hash >= 0) {
    fragment = encode(rest.slice(hash + 1), /["<>`]/);
    rest = rest.slice(0, hash);
  }
  let query: string | null = null;
  const scheme = /^([A-Za-z][A-Za-z0-9+.-]*):/.exec(rest);
  let name = '';
  if (scheme) {
    name = scheme[1].toLowerCase();
    if (!(name in DEFAULT_PORTS)) return null;
    rest = rest.slice(scheme[0].length);
  }
  // en: http:page.html under an http base is still relative: only // starts a new host.
  // pt: http:pagina.html numa base http ainda é relativa: só // começa um host novo.
  const relative = !scheme || (base !== null && base.scheme === name && !/^[\/\\]{2}/.test(rest));
  if (!relative) {
    rest = rest.replace(/^[\/\\]*/, '');
    const end = rest.search(/[\/\\?]/);
    const authority = end < 0 ? rest : rest.slice(0, end);
    rest = end < 0 ? '' : rest.slice(end);
    const m = /^([^:]*)(?::(\d*))?$/.exec(authority);
    if (!m || !m[1] || /[\s<>[\]^|%@]/.test(m[1])) return null;
    const port = m[2] ? Number(m[2]) : null;
    if (port !== null && port > 65535) return null;
    const q = rest.indexOf('?');
    if (q >= 0) {
      query = encode(rest.slice(q + 1), /["#<>']/);
      rest = rest.slice(0, q);
    }
    return {
      scheme: name, host: m[1].toLowerCase(), port: port === DEFAULT_PORTS[name] ? null : port,
      path: resolvePath([], rest, encode), query, fragment,
    };
  }
  // en: A relative reference: what it leaves out comes from the base.
  // pt: Uma referência relativa: o que ela não diz vem da base.
  if (!base) return null;
  const q = rest.indexOf('?');
  if (q >= 0) {
    query = encode(rest.slice(q + 1), /["#<>']/);
    rest = rest.slice(0, q);
  }
  if (/^[\/\\]{2}/.test(rest)) return parseURL(base.scheme + ':' + rest + (query !== null ? '?' + query : '') + (fragment !== null ? '#' + fragment : ''));
  if (rest === '') {
    return { ...base, path: base.path.slice(), query: q >= 0 ? query : base.query, fragment };
  }
  const start = /^[\/\\]/.test(rest) ? [] : base.path.slice(0, -1);
  return { ...base, path: resolvePath(start, rest, encode), query, fragment };
}

function utf8Percent(c: string): string {
  return utf8Bytes(c).map(b => '%' + b.toString(16).toUpperCase().padStart(2, '0')).join('');
}

// en: The JavaScriptCore of the app has no TextEncoder: UTF-8 by hand, for one character. The
// en: bits of the code are spread six to a byte after the first: >> 6 drops the six lowest bits,
// en: & 63 keeps only those six, and | sets the bits that mark each byte.
// pt: O JavaScriptCore do app não tem TextEncoder: UTF-8 à mão, para um caractere. Os bits do
// pt: código se espalham seis por byte depois do primeiro: >> 6 descarta os seis bits mais baixos,
// pt: & 63 guarda só esses seis, e | liga os bits que marcam cada byte.
function utf8Bytes(c: string): number[] {
  const code = c.codePointAt(0)!;
  if (code < 0x80) return [code];
  if (code < 0x800) return [0xc0 | (code >> 6), 0x80 | (code & 63)];
  if (code < 0x10000) return [0xe0 | (code >> 12), 0x80 | ((code >> 6) & 63), 0x80 | (code & 63)];
  return [0xf0 | (code >> 18), 0x80 | ((code >> 12) & 63), 0x80 | ((code >> 6) & 63), 0x80 | (code & 63)];
}

// en: Adds the segments of `path` to `start`: '.' adds nothing, '..' takes the last one away, and
// en: a path that ends in '.' or '..' ends in a directory.
// pt: Junta os segmentos de `path` a `start`: '.' não acrescenta nada, '..' tira o último, e um
// pt: caminho que termina em '.' ou '..' termina num diretório.
function resolvePath(start: string[], path: string, encode: (s: string, extra: RegExp) => string): string[] {
  const out = start.slice();
  const segments = path.replace(/^[\/\\]/, '').split(/[\/\\]/);
  segments.forEach((raw, k) => {
    const last = k === segments.length - 1;
    const seg = raw.toLowerCase().replace(/%2e/g, '.');
    if (seg === '..') {
      out.pop();
      if (last) out.push('');
    } else if (seg === '.') {
      if (last) out.push('');
    } else {
      out.push(encode(raw, /["#<>?^`{}]/));
    }
  });
  return out;
}

function serializeURL(url: URLRecord): string {
  return `${url.scheme}://${url.host}${url.port !== null ? ':' + url.port : ''}/${url.path.join('/')}`
    + (url.query !== null ? '?' + url.query : '') + (url.fragment !== null ? '#' + url.fragment : '');
}

// en: Back and forward: a list of visited addresses and where you are in it. A new visit drops
// en: everything after the current one.
// pt: Voltar e avançar: a lista dos endereços visitados e onde você está nela. Uma visita nova
// pt: apaga tudo o que vinha depois do atual.
class History {
  entries: string[] = [];
  index = -1;

  visit(url: string): void {
    this.entries = this.entries.slice(0, this.index + 1);
    this.entries.push(url);
    this.index = this.entries.length - 1;
  }

  get current(): string | null {
    return this.entries[this.index] ?? null;
  }

  back(): string | null {
    if (this.index > 0) this.index--;
    return this.current;
  }

  forward(): string | null {
    if (this.index < this.entries.length - 1) this.index++;
    return this.current;
  }

  get canGoBack(): boolean {
    return this.index > 0;
  }

  get canGoForward(): boolean {
    return this.index < this.entries.length - 1;
  }
}
