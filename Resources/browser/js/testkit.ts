/* O que os testes das peças do navegador usam. Carrega depois das peças, antes dos testes. */

/* Um token como o aluno o escreveria: <p id="a">, </p>, "texto", <!-- nota --> e <!DOCTYPE html>.
   Os testes comparam listas destas, que se leem melhor que objetos. Um objeto sem a forma de um
   token (um `type` errado, um campo que falta) volta como veio, para o aluno ver o que devolveu. */
function shownToken(token: Token): unknown {
  if (!isToken(token)) return token;
  switch (token.type) {
    case 'doctype':
      return `<!DOCTYPE ${token.name}>`;
    case 'start': {
      const attrs = token.attrs.map(a => ` ${a.name}=${JSON.stringify(a.value)}`).join('');
      return `<${token.name}${attrs}${token.selfClosing ? '/' : ''}>`;
    }
    case 'end':
      return `</${token.name}>`;
    case 'text':
      return JSON.stringify(token.data);
    case 'comment':
      return `<!--${token.data}-->`;
  }
}

function isToken(t: any): boolean {
  switch (t.type) {
    case 'start':
      return typeof t.name === 'string' && Array.isArray(t.attrs);
    case 'end':
    case 'doctype':
      return typeof t.name === 'string';
    default:
      return (t.type === 'text' || t.type === 'comment') && typeof t.data === 'string';
  }
}

function shownTokens(tokens: unknown): unknown {
  return Array.isArray(tokens) ? tokens.map(t => (t && typeof t === 'object' ? shownToken(t as Token) : t)) : tokens;
}

/* A foto do WebKit: o que ele fez com o documento `doc` da janela `win`, que tem `width` de
   largura. Os elementos são nomeados pelo caminho de índices na árvore, que é o mesmo nos dois
   lados quando as árvores batem. Roda dentro do WebKit, sem nada de fora: o conform.swift a manda
   para um WKWebView, e o laboratório a roda no iframe do lado do WebKit. */
function webkitTruth(doc: any, win: any, width: number, props: string[]): any {
  const path = el => { const out = []; for (let n = el; n && n.parentElement; n = n.parentElement) out.unshift([...n.parentElement.children].indexOf(n)); return out.join('.'); };
  const tree = (() => {
    const out = [];
    const walk = (node, depth) => {
      const pad = '| ' + '  '.repeat(depth);
      if (node.nodeType === 1) {
        const tag = node.tagName.toLowerCase();
        out.push(pad + '<' + tag + '>');
        for (const name of [...node.attributes].map(a => a.name).sort()) out.push(pad + '  ' + name + '="' + node.getAttribute(name) + '"');
        for (const c of node.childNodes) walk(c, depth + 1);
      } else if (node.nodeType === 3) out.push(pad + '"' + node.data + '"');
      else if (node.nodeType === 8) out.push(pad + '<!-- ' + node.data + ' -->');
    };
    for (const c of doc.childNodes) if (c.nodeType !== 10) walk(c, 0);
    return out.join('\n');
  })();
  // Cada elemento como [caminho, tag, valores na ordem de props, retângulo, renderizado].
  const elements = [...doc.querySelectorAll('*')].map(el => {
    const cs = win.getComputedStyle(el); const r = el.getBoundingClientRect();
    return [path(el), el.tagName.toLowerCase(), props.map(p => cs.getPropertyValue(p)), [r.x, r.y, r.width, r.height], el.getClientRects().length > 0];
  });
  const words = [];
  const walker = doc.createTreeWalker(doc.body || doc.documentElement, 4);
  // Na mesma linha as palavras nunca se sobrepõem na horizontal; uma palavra que começa antes de
  // a anterior terminar está na linha de baixo, seja qual for o alinhamento ou a fonte.
  let lastRight = null, lastBlock = null;
  for (let n; (n = walker.nextNode());) {
    const parent = n.parentElement; if (!parent || win.getComputedStyle(parent).display === 'none') continue;
    let blk = parent; while (blk && win.getComputedStyle(blk).display !== 'block') blk = blk.parentElement;
    const re = /[^ \t\n\f]+/g; let m;
    while ((m = re.exec(n.data))) {
      const r = doc.createRange(); r.setStart(n, m.index); r.setEnd(n, m.index + m[0].length);
      // Uma palavra partida depois do hífen tem um retângulo por linha: a seguinte se compara
      // com o último. A folga de 1px cobre o arredondamento dos trechos.
      const rects = r.getClientRects(); const rc = rects[0]; if (!rc) continue;
      const end = rects[rects.length - 1];
      const nl = blk !== lastBlock || rc.x < lastRight - 1;
      words.push([m[0], nl, rc.x, rc.y]); lastRight = end.x + end.width; lastBlock = blk;
    }
  }
  // Os retângulos de um nó de texto inteiro são exatos, um por linha; os de um trecho no meio
  // do nó o WebKit arredonda, e por isso as palavras servem só para as quebras.
  const texts = [];
  const tw = doc.createTreeWalker(doc.body || doc.documentElement, 4);
  for (let n; (n = tw.nextNode());) {
    const r = doc.createRange(); r.selectNodeContents(n);
    const rects = [...r.getClientRects()].filter(q => q.width > 0).map(q => [q.x, q.y, q.width, q.height]);
    if (rects.length) texts.push(rects);
  }
  const hits = [];
  for (let k = 0; k < 40; k++) {
    const x = (k * 197) % width, y = Math.floor((k * 131) % Math.max(50, doc.documentElement.getBoundingClientRect().height));
    // O que o WebKit responde 0,03 px ao lado: num ponto em cima de uma borda a resposta muda,
    // e uma diferença ali não prova nada.
    const at = (px, py) => { const el = doc.elementFromPoint(px, py); return el ? path(el) : null; };
    const near = [[0.03, 0], [-0.03, 0], [0, 0.03], [0, -0.03]].map(([dx, dy]) => at(x + dx, y + dy));
    hits.push([x, y, at(x, y), near]);
  }
  return { tree, elements, words, texts, hits };
}

/* O juiz: o que as peças `P` fazem com uma página, comparado com o que o WebKit fez com ela (a
   foto que o `tools/browser/conform.swift` tira). Devolve as diferenças, em texto, e quantas
   coisas comparou. Com `treeOnly`, só a árvore. Cada diferença também vem em `found`, com onde ela
   está, para o laboratório desenhá-la sobre as duas páginas. */
const WEBKIT_WIDTH = 800;

/* Uma diferença com o lugar dela: o elemento (pelo caminho de índices desde o html, como na foto
   do WebKit), os retângulos que ela ocupa em cada lado, ou o ponto de um clique, e o valor de cada
   lado, tirado do texto. */
type Finding = {
  text: string;
  subject: string;
  mineValue: string;
  webkitValue: string;
  path: string | null;
  mineRects: number[][];
  webkitRects: number[][];
  point: number[] | null;
  /* O texto do nó, numa diferença de texto. */
  words: string | null;
};

/* As propriedades que a foto do WebKit guarda de cada elemento, nesta ordem. */
const WEBKIT_PROPS = ['display', 'font-size', 'font-weight', 'font-style', 'color', 'background-color', 'text-align',
  'padding-top', 'padding-right', 'padding-bottom', 'padding-left',
  'border-top-width', 'border-right-width', 'border-bottom-width', 'border-left-width',
  'border-top-color', 'border-left-color', 'line-height'];

function webkitDifferences(html: string, t: any, P: TestPieces, treeOnly = false, width = WEBKIT_WIDTH): { errs: string[]; found: Finding[]; counts: Record<string, number> } {
  const errs: string[] = [];
  const found: Finding[] = [];
  // Só retângulos que se veem: um elemento sem caixa (head, br) não tem onde ser desenhado.
  const visible = (rects: number[][]) => rects.filter(q => q[2] > 0 || q[3] > 0);
  const note = (text: string, where: { path?: string | null; mine?: number[][]; webkit?: number[][]; point?: number[]; words?: string } = {}) => {
    errs.push(text);
    const m = /^([\s\S]*?): mine ([\s\S]*) webkit ([\s\S]*)$/.exec(text);
    found.push({
      // Nos valores, um espaço depois de cada vírgula, para as listas de números quebrarem entre eles.
      text, subject: m ? m[1] : text, mineValue: m ? m[2].replace(/,(?! )/g, ', ') : '', webkitValue: m ? m[3].replace(/,(?! )/g, ', ') : '',
      path: where.path ?? null, mineRects: visible(where.mine ?? []), webkitRects: visible(where.webkit ?? []), point: where.point ?? null,
      words: where.words ?? null,
    });
  };
  if (treeOnly) {
    const tree = serializeTree(P.buildTree(P.tokenize(html)));
    if (tree !== t.tree) note(`tree of ${JSON.stringify(html)}:\n${tree}\nwebkit:\n${t.tree}`);
    return { errs, found, counts: { trees: 1 } };
  }
  const elements = t.elements.map(([path, tag, values, rect, rendered]: any) => ({
    path, tag, rect, rendered, style: Object.fromEntries(WEBKIT_PROPS.map((p, i) => [p, values[i]])),
  }));
  const r = render(html, width, P);
  const tree = serializeTree(r.document);
  if (tree !== t.tree) {
    const a = tree.split('\n'), b = t.tree.split('\n');
    const k = a.findIndex((line, i) => line !== b[i]);
    note(`tree differs at line ${k}: mine ${JSON.stringify(a[k])} webkit ${JSON.stringify(b[k])}`);
    return { errs, found, counts: {} };
  }
  const path = el => { const out = []; for (let n = el; n.parent && n.parent.kind === 'element'; n = n.parent) out.unshift(n.parent.children.filter(c => c.kind === 'element').indexOf(n)); return out.join('.'); };
  const byPath = new Map(elementsOf(r.document).map(el => [path(el), el]));
  const boxes = new Map();
  const inlineRects = new Map();
  const walk = box => {
    if (box.node && box.node.kind === 'element') boxes.set(box.node, box);
    for (const line of box.lines) for (const ir of line.inlines) {
      const list = inlineRects.get(ir.box.node) || []; list.push(ir); inlineRects.set(ir.box.node, list);
    }
    box.children.forEach(walk);
  };
  walk(r.root);
  // Onde o motor pôs um elemento: a caixa do bloco, ou os pedaços dele nas linhas.
  const placed = el => {
    const box = boxes.get(el);
    if (box && box.kind === 'block') return [[box.x, box.y, box.width, box.height]];
    return (inlineRects.get(el) || []).map(i => [i.x, i.y, i.width, i.height]);
  };
  const near = (a, b, tol) => Math.abs(a - b) <= tol;
  let styles = 0, rects = 0, inl = 0;
  for (const w of elements) {
    const el = byPath.get(w.path);
    if (!el) { note('no element at ' + w.path, { path: w.path, webkit: [w.rect] }); continue; }
    const s = r.styles.get(el);
    const name = el.tag + '@' + w.path;
    const at = { path: w.path, mine: placed(el), webkit: [w.rect] };
    const mine = {
      display: s.display, 'font-size': s['font-size'], 'font-weight': String(s['font-weight']), 'font-style': s['font-style'],
      color: colorText(s.color), 'background-color': colorText(s['background-color']), 'text-align': s['text-align'] === 'left' ? 'start' : s['text-align'],
      'border-top-color': colorText(s['border-top-color']), 'border-left-color': colorText(s['border-left-color']),
    };
    for (const [k, v] of Object.entries(mine)) {
      const theirs = w.style[k];
      const ok = k === 'font-size' ? near(parseFloat(theirs), v, 0.01) : theirs === v || (k === 'text-align' && theirs === 'left' && v === 'start');
      if (!ok) note(`style ${name} ${k}: mine ${v} webkit ${theirs}`, at);
      styles++;
    }
    for (const side of ['top', 'right', 'bottom', 'left']) {
      for (const p of ['padding-' + side, `border-${side}-width`]) {
        if (!near(parseFloat(w.style[p]), s[p], 0.01)) note(`style ${name} ${p}: mine ${s[p]} webkit ${w.style[p]}`, at);
      }
    }
    // getComputedStyle mostra a conta sem o corte em 1/64 que o layout faz: daí a folga.
    if (w.style['line-height'] !== 'normal' && s.display !== 'none') {
      const mineLh = s['line-height'] === 'normal' ? 'normal' : lineHeightOf(s);
      if (mineLh === 'normal' || !near(parseFloat(w.style['line-height']), mineLh, 0.035)) note(`style ${name} line-height: mine ${mineLh} webkit ${w.style['line-height']}`, at);
    } else if (s['line-height'] !== 'normal' && s.display !== 'none') {
      note(`style ${name} line-height: mine ${JSON.stringify(s['line-height'])} webkit normal`, at);
    }
    const box = boxes.get(el);
    if (box && (box.kind === 'block')) {
      rects++;
      const mineR = [box.x, box.y, box.width, box.height];
      if (mineR.some((v, k) => !near(v, w.rect[k], 0.02))) note(`box ${name}: mine ${mineR.map(v => +v.toFixed(3))} webkit ${w.rect.map(v => +v.toFixed(3))}`, at);
    } else if (inlineRects.has(el) && w.rendered) {
      inl++;
      const list = inlineRects.get(el);
      const x0 = Math.min(...list.map(i => i.x)), y0 = Math.min(...list.map(i => i.y));
      const x1 = Math.max(...list.map(i => i.x + i.width)), y1 = Math.max(...list.map(i => i.y + i.height));
      const mineR = [x0, y0, x1 - x0, y1 - y0];
      if (mineR.some((v, k) => !near(v, w.rect[k], 0.05))) note(`inline ${name}: mine ${mineR.map(v => +v.toFixed(3))} webkit ${w.rect.map(v => +v.toFixed(3))}`, { ...at, mine: [mineR] });
    }
  }
  // As palavras servem para conferir as quebras: mesma sequência, e cada uma na linha certa. Uma
  // palavra é um trecho sem espaço de um mesmo nó de texto, como do lado do WebKit: os dois
  // pedaços de "yo-yo" quebrado no hífen são uma palavra só. No fim da linha o motor já tirou o
  // espaço pendurado, e só o hífen continua a palavra na linha de baixo.
  const words = [];
  // O retângulo de cada palavra e o elemento do texto dela, para desenhar uma quebra diferente.
  const wordPlaces = [];
  const parentPath = node => node && node.parent && node.parent.kind === 'element' ? path(node.parent) : null;
  let prev = null;
  const lineWalk = box => {
    box.lines.forEach(line => {
      for (const f of line.fragments) {
        const text = f.text.replace(/ $/, '');
        if (!text) { if (prev) prev.spaced = true; continue; }
        const glued = prev && prev.box === f.box && !prev.spaced && (prev.line === line || prev.text.endsWith('-'));
        const m = fontMetrics(f.font);
        if (glued) {
          words[words.length - 1][0] += text;
          const place = wordPlaces[wordPlaces.length - 1];
          if (prev.line === line) place.rect[2] = f.x + f.width - place.rect[0];
        } else {
          words.push([text, !prev || prev.line !== line || prev.block !== box, f.x, f.baseline - m.ascent]);
          wordPlaces.push({ path: parentPath(f.box.node), rect: [f.x, f.baseline - m.ascent, f.width, m.ascent + m.descent] });
        }
        prev = { box: f.box, spaced: f.text.endsWith(' '), line, block: box, text };
      }
    });
    box.children.forEach(child => { prev = null; lineWalk(child); });
  };
  lineWalk(r.root);
  if (words.length !== t.words.length) note(`word count: mine ${words.length} webkit ${t.words.length}`);
  let breaks = 0;
  for (let i = 0; i < Math.min(words.length, t.words.length); i++) {
    const m = words[i], w = t.words[i];
    // A foto do WebKit guarda só onde a palavra começa; a largura e a altura são as do motor.
    const { path: at, rect } = wordPlaces[i];
    const where = { path: at, mine: [rect], webkit: [[w[2], w[3], rect[2], rect[3]]] };
    if (m[0] !== w[0]) { note(`word ${i}: mine ${JSON.stringify(m[0])} webkit ${JSON.stringify(w[0])}`, where); break; }
    if (i > 0 && m[1] !== w[1] && breaks++ < 2) note(`break before word ${i} ${JSON.stringify(w[0])}: mine ${m[1]} webkit ${w[1]}`, where);
  }
  // Os trechos de texto, nó por nó, na ordem do documento.
  const mineTexts = [];
  const textPaths = [];
  const textWords = [];
  const textWalk = box => {
    if (box.kind === 'text') {
      const rects = [];
      const visit = b => {
        for (const line of b.lines) {
          let last = null;
          for (const f of line.fragments) if (f.box === box) {
            const m = fontMetrics(f.font);
            if (last && last.line === line) { last.rect[2] = f.x + f.width - last.rect[0]; continue; }
            last = { line, rect: [f.x, f.baseline - m.ascent, f.width, m.ascent + m.descent] };
            rects.push(last.rect);
          }
        }
        b.children.forEach(visit);
      };
      visit(r.root);
      // Como na foto do WebKit, um texto de largura zero (fonte de tamanho 0) não conta.
      const wide = rects.filter(q => q[2] > 0);
      if (wide.length) {
        mineTexts.push(wide);
        textPaths.push(parentPath(box.node));
        textWords.push(String(box.text ?? ''));
      }
    }
    box.children.forEach(textWalk);
  };
  textWalk(r.root);
  let textErrs = 0;
  if (mineTexts.length !== t.texts.length) note(`text nodes: mine ${mineTexts.length} webkit ${t.texts.length}`);
  // O WebKit às vezes parte a linha de um nó em vários retângulos encostados: junta.
  const joined = rects => rects.reduce((out, q) => {
    const p = out[out.length - 1];
    if (p && near(p[1], q[1], 0.02) && near(p[0] + p[2], q[0], 0.02)) p[2] = q[0] + q[2] - p[0];
    else out.push(q.slice());
    return out;
  }, []);
  for (let i = 0; i < Math.min(mineTexts.length, t.texts.length); i++) {
    const a = joined(mineTexts[i]), b = joined(t.texts[i]);
    const bad = a.length !== b.length || a.some((q, k) => q.some((v, j) => !near(v, b[k][j], 0.02)));
    if (bad && textErrs++ < 3) note(`text ${i}: mine ${JSON.stringify(a.map(q => q.map(v => +v.toFixed(3))))} webkit ${JSON.stringify(b.map(q => q.map(v => +v.toFixed(3))))}`, { path: textPaths[i], mine: a, webkit: b, words: textWords[i] });
  }
  let hits = 0;
  let edges = 0;
  for (const [x, y, p, around] of t.hits) {
    const el = P.hitTest(r.root, x, y);
    const mine = el ? path(el) : null;
    hits++;
    if (mine !== p && around.includes(mine)) { edges++; continue; }
    const rectOf = q => { const w = elements.find(e => e.path === q); return w ? ' [' + w.rect.map(v => +v.toFixed(2)) + ']' : ''; };
    if (mine !== p) note(`hit at ${x},${y}: mine ${mine === null ? 'null' : (el.tag + '@' + mine + rectOf(mine))} webkit ${p === null ? 'null' : (byPath.get(p)?.tag + '@' + p + rectOf(p))}`, { path: p ?? mine, point: [x, y] });
  }
  return { errs, found, counts: { styles, rects, inlines: inl, words: t.words.length, texts: t.texts.length, hits, 'hits on an edge': edges } };
}

/* As suítes oficiais, filtradas pelo subconjunto do curso (html5lib.ts e urlcases.ts, gravados por
   tools/browser/suites.mjs). Cada caso que difere vira uma linha de texto. */
function tokenSuiteDifferences(P: TestPieces, cases = HTML5LIB_TOKENS): string[] {
  const out: string[] = [];
  for (const [input, tokens] of cases) {
    let got: unknown;
    try {
      got = shownTokens(P.tokenize(input));
    } catch (e) {
      got = String(e);
    }
    if (JSON.stringify(got) !== JSON.stringify(tokens)) out.push(`tokenize(${JSON.stringify(input)}): ${JSON.stringify(got)}, e não ${JSON.stringify(tokens)}`);
  }
  return out;
}

function treeSuiteDifferences(P: TestPieces, cases = HTML5LIB_TREES): string[] {
  const out: string[] = [];
  for (const [input, tree] of cases) {
    let got: string;
    try {
      got = serializeTree(P.buildTree(P.tokenize(input)));
    } catch (e) {
      got = String(e);
    }
    if (got !== tree) out.push(`árvore de ${JSON.stringify(input)}:\n${got}\ne não\n${tree}`);
  }
  return out;
}

function urlSuiteDifferences(P: TestPieces, cases = URL_CASES): string[] {
  const out: string[] = [];
  for (const [input, base, href] of cases) {
    let got: string | null;
    try {
      const url = P.parseURL(input, base === null ? null : P.parseURL(base));
      got = url ? P.serializeURL(url) : null;
    } catch (e) {
      got = String(e);
    }
    if (got !== href) out.push(`${JSON.stringify(input)} na base ${JSON.stringify(base)}: ${JSON.stringify(got)}, e não ${JSON.stringify(href)}`);
  }
  return out;
}

/* Para os testes de um checkpoint: roda a suíte em silêncio, e o primeiro caso que difere vira um
   passo com a entrada e o esperado. Se todos batem, um passo só conta quantos. */
function checkTokenSuite(t: TestContext, P: TestPieces, all: (n: number) => string): void {
  for (const [input, tokens] of HTML5LIB_TOKENS) {
    let error: unknown = null;
    let got: unknown = null;
    try {
      got = shownTokens(P.tokenize(input));
    } catch (e) {
      error = e;
    }
    if (!error && __tests.same(got, tokens)) continue;
    t.expect(`tokenize(${JSON.stringify(input)})`, () => {
      if (error) throw error;
      return got;
    }, tokens);
    return;
  }
  t.expect(all(HTML5LIB_TOKENS.length), () => HTML5LIB_TOKENS.length, HTML5LIB_TOKENS.length);
}

/* Uma árvore como os testes a mostram: um nó por item, com dois espaços por nível, os atributos
   embaixo do elemento e o texto entre aspas como no JSON, para uma quebra de linha aparecer como
   \n em vez de partir o nó em dois. */
function shownTree(doc: DocumentNode): string[] {
  const out: string[] = [];
  const walk = (node: DomNode, depth: number) => {
    const pad = '  '.repeat(depth);
    if (node.kind === 'element') {
      out.push(`${pad}<${node.tag}>`);
      for (const name of Object.keys(node.attrs).sort()) out.push(`${pad}  ${name}=${JSON.stringify(node.attrs[name])}`);
      node.children.forEach(child => walk(child, depth + 1));
    } else if (node.kind === 'text') {
      out.push(pad + JSON.stringify(node.data));
    } else {
      out.push(`${pad}<!-- ${node.data} -->`);
    }
  };
  doc.children.forEach(child => walk(child, 0));
  return out;
}

function checkTreeSuite(t: TestContext, P: TestPieces, all: (n: number) => string): void {
  for (const [input, tree] of HTML5LIB_TREES) {
    let error: unknown = null;
    let got: DocumentNode | null = null;
    try {
      got = P.buildTree(P.tokenize(input));
      if (serializeTree(got) === tree) continue;
    } catch (e) {
      error = e;
    }
    // O esperado aparece como nos outros testes: a árvore da referência, que passa na suíte.
    t.expect(`buildTree(tokenize(${JSON.stringify(input)}))`, () => {
      if (error) throw error;
      return shownTree(got!);
    }, shownTree(__reference.buildTree(__reference.tokenize(input))));
    return;
  }
  t.expect(all(HTML5LIB_TREES.length), () => HTML5LIB_TREES.length, HTML5LIB_TREES.length);
}

/* ---------- Do CSS ao estilo ---------- */

const VALUED_TOKENS = new Set(['ident', 'function', 'at-keyword', 'string', 'hash', 'number', 'percentage', 'dimension', 'delim']);

/* Um token de CSS como os testes o mostram: o tipo e o valor, "ident color", "hash fff id",
   "dimension 12 px". O que não tem os campos do tipo aparece como veio. */
function shownCSSToken(t: CssToken): unknown {
  if (typeof t?.type !== 'string') return t;
  const missing = (field: string) => (t as Record<string, unknown>)[field] === undefined;
  if (VALUED_TOKENS.has(t.type) && missing('value') || t.type === 'dimension' && missing('unit')) return t;
  switch (t.type) {
    case 'ident': case 'function': case 'at-keyword': return `${t.type} ${t.value}`;
    case 'string': return `string ${JSON.stringify(t.value)}`;
    case 'hash': return `hash ${t.value}${t.id ? ' id' : ''}`;
    case 'number': case 'percentage': return `${t.type} ${t.value}`;
    case 'dimension': return `dimension ${t.value} ${t.unit}`;
    case 'delim': return `delim ${t.value}`;
    default: return t.type;
  }
}

function shownCSSTokens(tokens: CssToken[]): unknown[] {
  return tokens.map(shownCSSToken);
}

/* Uma regra numa linha: o seletor como foi escrito e as declarações, "p { color: red }". */
function shownRules(rules: Rule[]): string[] {
  return rules.map(rule => {
    const body = rule.declarations.map(d => `${d.name}: ${cssText(d.value)}${d.important ? ' !important' : ''}`).join('; ');
    return `${cssText(rule.prelude)} ${body ? `{ ${body} }` : '{}'}`;
  });
}

/* Um seletor numa linha, com a especificidade: "div > p.nota (0,1,2)". null fica null. */
function shownSelectors(list: Selector[] | null): string[] | null {
  if (!list) return null;
  return list.map(s => {
    const text = s.compounds.map((c, k) => {
      const own = (c.tag ?? '') + c.ids.map(id => '#' + id).join('') + c.classes.map(n => '.' + n).join('');
      return k === 0 ? own : (c.combinator === '>' ? ' > ' : ' ') + own;
    }).join('');
    return `${text} (${s.specificity.join(',')})`;
  });
}

/* Um elemento como os testes o nomeiam: p#a.b.c. */
function elementLabel(el: ElementNode): string {
  return el.tag + (el.attrs.id ? '#' + el.attrs.id : '') + (el.attrs.class ? '.' + el.attrs.class.trim().split(/\s+/).join('.') : '');
}

/* A página montada com as peças de referência: o documento e as folhas (a do navegador e as dos
   <style>), para os testes de seletores e de cascata não dependerem de outras peças do aluno. */
function pageOf(html: string, agentCss = AGENT_CSS): { document: DocumentNode; sheets: StyleSheet[] } {
  const R = __reference;
  const document = R.buildTree(R.tokenize(html));
  const author = elementsOf(document).filter(el => el.tag === 'style')
    .map(el => ({ origin: 'author' as Origin, rules: R.parseStylesheet(textContent(el)) }));
  return { document, sheets: [{ origin: 'agent', rules: R.parseStylesheet(agentCss) }, ...author] };
}

/* Os elementos de `html` que o seletor pega, na ordem do documento. */
function selectIn(P: TestPieces, html: string, selector: string): string[] | null {
  const list = P.parseSelectors(__reference.tokenizeCSS(selector));
  if (!list) return null;
  return elementsOf(pageOf(html).document).filter(el => list.some(s => P.matches(el, s))).map(elementLabel);
}

function byId(doc: DocumentNode, id: string): ElementNode {
  const el = elementsOf(doc).find(e => e.attrs.id === id);
  if (!el) throw new Error('no element with id ' + id);
  return el;
}

/* O valor declarado de cada propriedade pedida, depois da cascata; "—" quando nenhuma regra a
   declara. */
function declaredIn(P: TestPieces, html: string, id: string, names: string[]): string[] {
  return declaredUnder(P, AGENT_CSS, html, id, names);
}

/* O mesmo, com `agentCss` no lugar da folha do navegador: a AGENT_CSS do curso não tem nenhum
   !important, e sem isto a posição mais forte da cascata ficava sem teste. */
function declaredUnder(P: TestPieces, agentCss: string, html: string, id: string, names: string[]): string[] {
  const page = pageOf(html, agentCss);
  const declared = P.cascade(byId(page.document, id), page.sheets, P);
  return names.map(name => `${name}: ${declared[name] ? cssText(declared[name]) : '—'}`);
}

function shownStyleValue(value: unknown): string {
  if (Array.isArray(value) && value.length === 4) return colorText(value as Color);
  if (value && typeof value === 'object' && 'factor' in (value as any)) return `${(value as any).factor} × font-size`;
  return String(value);
}

/* O estilo computado das propriedades pedidas, com computeStyle de P em cada elemento, do html
   até o do id: o pai já computado é o que a herança usa. */
function computedIn(P: TestPieces, html: string, id: string, names: string[]): string[] {
  const page = pageOf(html);
  const target = byId(page.document, id);
  const chain: ElementNode[] = [];
  for (let n: ParentNode | null = target; n && n.kind === 'element'; n = n.parent) chain.unshift(n);
  let style = INITIAL_STYLE;
  for (const el of chain) style = P.computeStyle(el, page.sheets, style, P);
  return names.map(name => `${name}: ${shownStyleValue((style as any)[name])}`);
}

/* As páginas que o WebKit desenhou (webkitcases.ts), julgadas com as peças de P: a primeira
   diferença vira um passo com o valor do WebKit como esperado. `kinds` limita a conferência aos
   tipos de diferença que dizem respeito ao checkpoint ("style", "box", "word"...); sem ele, vale
   tudo. */
function checkWebKit(t: TestContext, P: TestPieces, all: (pages: number, checks: number) => string, kinds?: string[], counted?: string[]): void {
  let checks = 0;
  for (const c of WEBKIT_CASES) {
    let out: { errs: string[]; counts: Record<string, number> };
    try {
      out = webkitDifferences(c.html, c.truth, P);
    } catch (e) {
      t.expect(`render(${JSON.stringify(c.html.slice(0, 60))}…)`, () => { throw e; }, __tests.t('no exception', 'nenhuma exceção'));
      return;
    }
    const err = out.errs.find(e => !kinds || e.startsWith('tree ') || kinds.some(k => e.startsWith(k + ' ')));
    if (err) {
      const page = JSON.stringify(c.html.slice(0, 80)) + '…';
      const m = /^style (\S+) (\S+): mine (.*) webkit (.*)$/.exec(err) ?? /^(.*?): mine ([\s\S]*) webkit ([\s\S]*)$/.exec(err);
      if (m && m.length === 5) t.expect(`getComputedStyle(${m[1]}).${m[2]}, ${page}`, () => m[3], m[4]);
      else if (m) t.expect(`${m[1]}, ${page}`, () => m[2], m[3]);
      else t.expect(`${err}, ${page}`, () => __tests.t('differs', 'diferente'), __tests.t('the same as WebKit', 'igual ao WebKit'));
      return;
    }
    for (const [k, n] of Object.entries(out.counts)) if (!counted || counted.includes(k)) checks += n;
  }
  t.expect(all(WEBKIT_CASES.length, checks), () => 0, 0);
}

/* Só o estilo computado, para os checkpoints da cascata. */
function checkWebKitStyles(t: TestContext, P: TestPieces, all: (pages: number, styles: number) => string): void {
  checkWebKit(t, P, all, ['style'], ['styles']);
}

/* ---------- Caixas e linhas ---------- */

function shownNumber(v: number): string {
  return String(+v.toFixed(3));
}

function shownRect(r: { x: number; y: number; width: number; height: number }): string {
  return `${shownNumber(r.x)},${shownNumber(r.y)} ${shownNumber(r.width)}×${shownNumber(r.height)}`;
}

/* A árvore de caixas que buildBoxes de P monta sobre a árvore e os estilos de referência, uma
   caixa por linha: block p, inline b, anonymous, text "..." e break. */
function shownBoxes(P: TestPieces, html: string): string[] {
  const r = render(html, WEBKIT_WIDTH, __reference);
  const root = r.document.children.find(n => n.kind === 'element') as ElementNode;
  const out: string[] = [];
  const walk = (box: Box, depth: number) => {
    const pad = '  '.repeat(depth);
    if (box.kind === 'text') out.push(`${pad}text ${JSON.stringify(box.text ?? '')}`);
    else if (box.kind === 'break' || box.kind === 'anonymous') out.push(pad + box.kind);
    else out.push(`${pad}${box.kind} ${boxLabel(box)}`);
    box.children.forEach(child => walk(child, depth + 1));
  };
  walk(P.buildBoxes(root, el => r.styles.get(el)!), 0);
  return out;
}

/* Os blocos da página montada com P, cada um com a caixa da borda. */
function blocksIn(P: TestPieces, html: string): string[] {
  const out: string[] = [];
  const walk = (box: Box) => {
    if (box.kind === 'block') out.push(`${boxLabel(box)} ${shownRect(box)}`);
    else if (box.kind === 'anonymous') out.push(`anonymous ${shownRect(box)}`);
    box.children.forEach(walk);
  };
  walk(render(html, WEBKIT_WIDTH, P).root);
  return out;
}

/* A margem que layoutBlock guardou em cada bloco: cima, direita, baixo e esquerda, com as auto já
   resolvidas. */
function marginsIn(P: TestPieces, html: string): string[] {
  const out: string[] = [];
  const walk = (box: Box) => {
    const m = box.margin;
    if (box.kind === 'block') out.push(`${boxLabel(box)} margin ${[m.top, m.right, m.bottom, m.left].map(shownNumber).join(' ')}`);
    box.children.forEach(walk);
  };
  walk(render(html, WEBKIT_WIDTH, P).root);
  return out;
}

/* As linhas de cada bloco de texto, com a largura; uma linha vazia separa os blocos. */
function linesIn(P: TestPieces, html: string): string[] {
  const out: string[] = [];
  const walk = (box: Box) => {
    if (box.lines.length) {
      if (out.length) out.push('');
      for (const line of box.lines) out.push(`${JSON.stringify(line.fragments.map(f => f.text).join(''))} ${shownNumber(line.width)}`);
    }
    box.children.forEach(walk);
  };
  walk(render(html, WEBKIT_WIDTH, P).root);
  return out;
}

/* Cada linha com y, altura e linha de base, os pedaços de texto no seu x e, embaixo, o retângulo
   de cada elemento em linha. */
function lineBoxesIn(P: TestPieces, html: string): string[] {
  const out: string[] = [];
  const walk = (box: Box) => {
    for (const line of box.lines) {
      const texts = line.fragments.map(f => `${JSON.stringify(f.text)}@${shownNumber(f.x)}`).join(' ');
      out.push(`y ${shownNumber(line.y)} h ${shownNumber(line.height)} baseline ${shownNumber(line.baseline)}: ${texts}`);
      for (const r of line.inlines) out.push(`  ${boxLabel(r.box)} ${shownRect(r)}`);
    }
    box.children.forEach(walk);
  };
  walk(render(html, WEBKIT_WIDTH, P).root);
  return out;
}

/* O retângulo de cada linha: onde o texto dela começa, o topo, a largura do texto e a altura. */
function lineRectsIn(P: TestPieces, html: string): string[] {
  const out: string[] = [];
  const walk = (box: Box) => {
    for (const line of box.lines) out.push(shownRect(line));
    box.children.forEach(walk);
  };
  walk(render(html, WEBKIT_WIDTH, P).root);
  return out;
}

/* ---------- Pixels e cliques ---------- */

/* Um item da lista de pintura numa linha: rect x,y largura×altura cor, ou text "..." no ponto da
   linha de base, com a fonte e a cor. */
function shownItem(item: DisplayItem): string {
  if (item.type === 'rect') return `rect ${shownRect(item)} ${colorText(item.color)}`;
  const f = item.font;
  const font = [f.style === 'italic' ? 'italic' : '', f.weight !== 400 ? String(f.weight) : '', `${shownNumber(f.size)}px ${f.family}`].filter(Boolean).join(' ');
  return `text ${JSON.stringify(item.text)} ${shownNumber(item.x)},${shownNumber(item.y)} ${font} ${colorText(item.color)}`;
}

/* Um retângulo sem área, como o lado de uma borda numa caixa em que só sobram as bordas. */
function drawsNothing(line: string): boolean {
  return /^rect \S+ (?:0×|\S+×0 )/.test(line);
}

/* A lista de pintura da página: as caixas e as linhas são as de referência, e só o paint é de P. */
function paintedIn(P: TestPieces, html: string): string[] {
  const r = render(html, WEBKIT_WIDTH, __reference);
  return P.paint(r.root).map(shownItem);
}

/* A lista de pintura da página montada inteira com as peças de P. Serve aos checkpoints de antes
   da pintura, para mostrar com que fonte e com que cor cada pedaço de texto chega lá. */
function drawnIn(P: TestPieces, html: string): string[] {
  return render(html, WEBKIT_WIDTH, P).display.map(shownItem);
}

/* As páginas que o WebKit desenhou, pintadas com o paint de P e com o de referência: a primeira
   diferença vira um passo. Um retângulo sem área da referência pode faltar na lista de P, porque os
   pixels são os mesmos. A referência passou pelos pixels do WebKit em tools/browser/paint.swift. */
function checkPaint(t: TestContext, P: TestPieces, all: (pages: number, items: number) => string): void {
  let items = 0;
  for (const c of WEBKIT_CASES) {
    const expected = paintedIn(__reference, c.html);
    let got: string[];
    try {
      got = paintedIn(P, c.html);
    } catch (e) {
      t.expect(`paint(${JSON.stringify(c.html.slice(0, 60))}…)`, () => { throw e; }, __tests.t('no exception', 'nenhuma exceção'));
      return;
    }
    const wanted = expected.filter(line => !drawsNothing(line) || got.includes(line));
    const k = wanted.findIndex((line, i) => got[i] !== line);
    if (k >= 0 || got.length !== wanted.length) {
      const at = k >= 0 ? k : wanted.length;
      t.expect(`paint, item ${at + 1}, ${JSON.stringify(c.html.slice(0, 80))}…`, () => got[at] ?? __tests.t('(nothing)', '(nada)'), wanted[at] ?? __tests.t('(nothing)', '(nada)'));
      return;
    }
    items += expected.length;
  }
  t.expect(all(WEBKIT_CASES.length, items), () => 0, 0);
}

/* O elemento sob cada ponto, com o link acima dele quando há: "x,y p#a" ou "x,y b → page.html". */
function hitsIn(P: TestPieces, html: string, points: [number, number][]): string[] {
  const r = render(html, WEBKIT_WIDTH, __reference);
  return points.map(([x, y]) => {
    const el = P.hitTest(r.root, x, y);
    const href = el ? P.linkAt(el) : null;
    return `${x},${y} ${el ? elementLabel(el) : 'null'}${href !== null ? ' → ' + href : ''}`;
  });
}

/* Só o link, a partir do elemento de id dado. */
function linkFrom(P: TestPieces, html: string, id: string): string | null {
  return P.linkAt(byId(pageOf(html).document, id));
}

/* Uma URL em partes, como os testes a mostram, ou null. */
function urlParts(P: TestPieces, input: string, base: string | null = null): string[] | null {
  const b = base === null ? null : P.parseURL(base, null);
  const u = P.parseURL(input, b);
  if (!u) return null;
  return [`scheme ${u.scheme}`, `host ${u.host}`, `port ${u.port}`, `path ${JSON.stringify(u.path)}`, `query ${JSON.stringify(u.query)}`, `fragment ${JSON.stringify(u.fragment)}`];
}

/* A URL resolvida e escrita de volta, ou null. */
function resolved(P: TestPieces, input: string, base: string | null = null): string | null {
  const b = base === null ? null : P.parseURL(base, null);
  const u = P.parseURL(input, b);
  return u ? P.serializeURL(u) : null;
}

/* Uma sequência de passos num History novo ("visit a", "back", "forward"), e o estado depois de
   cada um: o endereço atual e se dá para voltar e avançar. back e forward devolvem o endereço
   atual; quando devolvem outra coisa, ela aparece ao lado. */
function historyAfter(P: TestPieces, steps: string[]): string[] {
  const h = new P.History();
  return steps.map(step => {
    const [op, arg] = step.split(' ');
    const returned = op === 'visit' ? (h.visit(arg), h.current) : op === 'back' ? h.back() : h.forward();
    const wrong = returned === h.current ? '' : ` (returned ${returned})`;
    return `${step}: ${h.current}${h.canGoBack ? ' ←' : ''}${h.canGoForward ? ' →' : ''}${wrong}`;
  });
}

function checkURLSuite(t: TestContext, P: TestPieces, all: (n: number) => string): void {
  for (const [input, base, href] of URL_CASES) {
    let error: unknown = null;
    let got: string | null = null;
    try {
      got = resolved(P, input, base);
    } catch (e) {
      error = e;
    }
    if (!error && got === href) continue;
    t.expect(`serializeURL(parseURL(${JSON.stringify(input)}${base === null ? '' : ', ' + JSON.stringify(base)}))`, () => {
      if (error) throw error;
      return got;
    }, href);
    return;
  }
  t.expect(all(URL_CASES.length), () => URL_CASES.length, URL_CASES.length);
}
