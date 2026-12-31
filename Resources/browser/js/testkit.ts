/* What the tests of the browser pieces use. Loads after the pieces, before the tests. */

/* A token as the learner would write it: <p id="a">, </p>, "texto", <!-- nota --> and <!DOCTYPE
   html>. The tests compare lists of these, which read better than objects. An object without the
   shape of a token (a wrong `type`, a missing field) comes back as is, so the learner sees what
   they returned. */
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

/* The WebKit snapshot: what it did with the document `doc` of the window `win`, which is `width`
   wide. Elements are named by their path of indices in the tree, which is the same on both sides
   when the trees match. Runs inside WebKit, with nothing from outside: conform.swift sends it to a
   WKWebView, and the lab runs it in the iframe on the WebKit side. */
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
  // Each element as [path, tag, values in the order of props, rectangle, rendered].
  const elements = [...doc.querySelectorAll('*')].map(el => {
    const cs = win.getComputedStyle(el); const r = el.getBoundingClientRect();
    return [path(el), el.tagName.toLowerCase(), props.map(p => cs.getPropertyValue(p)), [r.x, r.y, r.width, r.height], el.getClientRects().length > 0];
  });
  const words = [];
  const walker = doc.createTreeWalker(doc.body || doc.documentElement, 4);
  // On the same line words never overlap horizontally; a word that starts before the previous one
  // ends is on the line below, whatever the alignment or the font.
  let lastRight = null, lastBlock = null;
  for (let n; (n = walker.nextNode());) {
    const parent = n.parentElement; if (!parent || win.getComputedStyle(parent).display === 'none') continue;
    let blk = parent; while (blk && win.getComputedStyle(blk).display !== 'block') blk = blk.parentElement;
    const re = /[^ \t\n\f]+/g; let m;
    while ((m = re.exec(n.data))) {
      const r = doc.createRange(); r.setStart(n, m.index); r.setEnd(n, m.index + m[0].length);
      // A word broken after the hyphen has one rectangle per line: the next one is compared with
      // the last. The 1px slack covers the rounding of the ranges.
      const rects = r.getClientRects(); const rc = rects[0]; if (!rc) continue;
      const end = rects[rects.length - 1];
      const nl = blk !== lastBlock || rc.x < lastRight - 1;
      words.push([m[0], nl, rc.x, rc.y]); lastRight = end.x + end.width; lastBlock = blk;
    }
  }
  // The rectangles of a whole text node are exact, one per line; WebKit rounds those of a range in
  // the middle of the node, so words serve only for the line breaks.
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
    // What WebKit answers 0.03 px to the side: at a point right on an edge the answer changes, and
    // a difference there proves nothing.
    const at = (px, py) => { const el = doc.elementFromPoint(px, py); return el ? path(el) : null; };
    const near = [[0.03, 0], [-0.03, 0], [0, 0.03], [0, -0.03]].map(([dx, dy]) => at(x + dx, y + dy));
    hits.push([x, y, at(x, y), near]);
  }
  return { tree, elements, words, texts, hits };
}

/* The judge: what the pieces `P` do with a page, compared with what WebKit did with it (the
   snapshot that `tools/browser/conform.swift` takes). Returns the differences, as text, and how
   many things it compared. With `treeOnly`, only the tree. Each difference also comes in `found`,
   with where it is, so the lab can draw it over both pages. */
const WEBKIT_WIDTH = 800;

/* A difference with its place: the element (by the path of indices from html, as in the WebKit
   snapshot), the rectangles it occupies on each side, or the point of a click, and each side's
   value, taken from the text. */
type Finding = {
  text: string;
  subject: string;
  mineValue: string;
  webkitValue: string;
  path: string | null;
  mineRects: number[][];
  webkitRects: number[][];
  point: number[] | null;
  /* The node's text, in a text difference. */
  words: string | null;
};

/* The properties the WebKit snapshot keeps for each element, in this order. */
const WEBKIT_PROPS = ['display', 'font-size', 'font-weight', 'font-style', 'color', 'background-color', 'text-align',
  'padding-top', 'padding-right', 'padding-bottom', 'padding-left',
  'border-top-width', 'border-right-width', 'border-bottom-width', 'border-left-width',
  'border-top-color', 'border-left-color', 'line-height'];

function webkitDifferences(html: string, t: any, P: TestPieces, treeOnly = false, width = WEBKIT_WIDTH): { errs: string[]; found: Finding[]; counts: Record<string, number> } {
  const errs: string[] = [];
  const found: Finding[] = [];
  // Only visible rectangles: an element without a box (head, br) has nowhere to be drawn.
  const visible = (rects: number[][]) => rects.filter(q => q[2] > 0 || q[3] > 0);
  const note = (text: string, where: { path?: string | null; mine?: number[][]; webkit?: number[][]; point?: number[]; words?: string } = {}) => {
    errs.push(text);
    const m = /^([\s\S]*?): mine ([\s\S]*) webkit ([\s\S]*)$/.exec(text);
    found.push({
      // In values, a space after each comma, so that lists of numbers can wrap between them.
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
  // Where the engine put an element: the block's box, or its pieces on the lines.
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
    // getComputedStyle shows the value without the 1/64 truncation that layout does: hence the slack.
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
  // The words are there to check the line breaks: same sequence, and each on the right line. A word
  // is a snippet without spaces from a single text node, as on the WebKit side: the two pieces of
  // "yo-yo" broken at the hyphen are a single word. At the end of the line the engine has already
  // removed the hanging space, and only the hyphen continues the word on the line below.
  const words = [];
  // Each word's rectangle and the element of its text, to draw a different line break.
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
    // The WebKit snapshot keeps only where the word starts; width and height are the engine's.
    const { path: at, rect } = wordPlaces[i];
    const where = { path: at, mine: [rect], webkit: [[w[2], w[3], rect[2], rect[3]]] };
    if (m[0] !== w[0]) { note(`word ${i}: mine ${JSON.stringify(m[0])} webkit ${JSON.stringify(w[0])}`, where); break; }
    if (i > 0 && m[1] !== w[1] && breaks++ < 2) note(`break before word ${i} ${JSON.stringify(w[0])}: mine ${m[1]} webkit ${w[1]}`, where);
  }
  // The text passages, node by node, in document order.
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
      // As in the WebKit snapshot, a zero-width text (font size 0) does not count.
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
  // WebKit sometimes splits a node's line into several adjacent rectangles: join them.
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

/* The official suites, filtered to the course's subset (html5lib.ts and urlcases.ts, written by
   tools/browser/suites.mjs). Each case that differs becomes a line of text. */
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

/* For a checkpoint's tests: runs the suite silently, and the first case that differs becomes a step
   with the input and the expected value. If all match, a single step reports how many. */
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

/* A tree as the tests show it: one node per item, with two spaces per level, attributes below the
   element and text in quotes as in JSON, so that a line break shows up as \n instead of splitting
   the node in two. */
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
    // The expected value appears as in the other tests: the reference tree, which passes the suite.
    t.expect(`buildTree(tokenize(${JSON.stringify(input)}))`, () => {
      if (error) throw error;
      return shownTree(got!);
    }, shownTree(__reference.buildTree(__reference.tokenize(input))));
    return;
  }
  t.expect(all(HTML5LIB_TREES.length), () => HTML5LIB_TREES.length, HTML5LIB_TREES.length);
}

/* ---------- From CSS to style ---------- */

const VALUED_TOKENS = new Set(['ident', 'function', 'at-keyword', 'string', 'hash', 'number', 'percentage', 'dimension', 'delim']);

/* A CSS token as the tests show it: type and value, "ident color", "hash fff id", "dimension 12
   px". One that lacks the fields of its type appears as is. */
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

/* A rule on one line: the selector as written and the declarations, "p { color: red }". */
function shownRules(rules: Rule[]): string[] {
  return rules.map(rule => {
    const body = rule.declarations.map(d => `${d.name}: ${cssText(d.value)}${d.important ? ' !important' : ''}`).join('; ');
    return `${cssText(rule.prelude)} ${body ? `{ ${body} }` : '{}'}`;
  });
}

/* A selector on one line, with its specificity: "div > p.nota (0,1,2)". null stays null. */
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

/* An element as the tests name it: p#a.b.c. */
function elementLabel(el: ElementNode): string {
  return el.tag + (el.attrs.id ? '#' + el.attrs.id : '') + (el.attrs.class ? '.' + el.attrs.class.trim().split(/\s+/).join('.') : '');
}

/* The page built with the reference pieces: the document and the sheets (the browser's and those of
   the <style> elements), so that the selector and cascade tests do not depend on the learner's
   other pieces. */
function pageOf(html: string, agentCss = AGENT_CSS): { document: DocumentNode; sheets: StyleSheet[] } {
  const R = __reference;
  const document = R.buildTree(R.tokenize(html));
  const author = elementsOf(document).filter(el => el.tag === 'style')
    .map(el => ({ origin: 'author' as Origin, rules: R.parseStylesheet(textContent(el)) }));
  return { document, sheets: [{ origin: 'agent', rules: R.parseStylesheet(agentCss) }, ...author] };
}

/* The elements of `html` that the selector matches, in document order. */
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

/* The declared value of each requested property, after the cascade; "—" when no rule declares it. */
function declaredIn(P: TestPieces, html: string, id: string, names: string[]): string[] {
  return declaredUnder(P, AGENT_CSS, html, id, names);
}

/* The same, with `agentCss` in place of the browser sheet: the course's AGENT_CSS has no !important
   at all, and without this the strongest position of the cascade went untested. */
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

/* The computed style of the requested properties, with P's computeStyle on each element, from html
   down to the one with the id: the already computed parent is what inheritance uses. */
function computedIn(P: TestPieces, html: string, id: string, names: string[]): string[] {
  const page = pageOf(html);
  const target = byId(page.document, id);
  const chain: ElementNode[] = [];
  for (let n: ParentNode | null = target; n && n.kind === 'element'; n = n.parent) chain.unshift(n);
  let style = INITIAL_STYLE;
  for (const el of chain) style = P.computeStyle(el, page.sheets, style, P);
  return names.map(name => `${name}: ${shownStyleValue((style as any)[name])}`);
}

/* The pages WebKit drew (webkitcases.ts), judged with the pieces from P: the first difference
   becomes a step with WebKit's value as the expected one. `kinds` limits the check to the kinds of
   difference that concern the checkpoint ("style", "box", "word"...); without it, everything
   counts. */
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

/* Only the computed style, for the cascade checkpoints. */
function checkWebKitStyles(t: TestContext, P: TestPieces, all: (pages: number, styles: number) => string): void {
  checkWebKit(t, P, all, ['style'], ['styles']);
}

/* ---------- Boxes and lines ---------- */

function shownNumber(v: number): string {
  return String(+v.toFixed(3));
}

function shownRect(r: { x: number; y: number; width: number; height: number }): string {
  return `${shownNumber(r.x)},${shownNumber(r.y)} ${shownNumber(r.width)}×${shownNumber(r.height)}`;
}

/* The box tree that P's buildBoxes builds over the reference tree and styles, one box per line:
   block p, inline b, anonymous, text "..." and break. */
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

/* The blocks of the page built with P, each with its border box. */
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

/* The margin layoutBlock stored in each block: top, right, bottom and left, with the auto ones
   already resolved. */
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

/* The lines of each text block, with the width; an empty line separates the blocks. */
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

/* Each line with y, height and baseline, the text pieces at their x and, below, the rectangle of
   each inline element. */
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

/* The rectangle of each line: where its text starts, the top, the text width and the height. */
function lineRectsIn(P: TestPieces, html: string): string[] {
  const out: string[] = [];
  const walk = (box: Box) => {
    for (const line of box.lines) out.push(shownRect(line));
    box.children.forEach(walk);
  };
  walk(render(html, WEBKIT_WIDTH, P).root);
  return out;
}

/* ---------- Pixels and clicks ---------- */

/* An item of the display list on one line: rect x,y width×height color, or text "..." at the
   baseline point, with font and color. */
function shownItem(item: DisplayItem): string {
  if (item.type === 'rect') return `rect ${shownRect(item)} ${colorText(item.color)}`;
  const f = item.font;
  const font = [f.style === 'italic' ? 'italic' : '', f.weight !== 400 ? String(f.weight) : '', `${shownNumber(f.size)}px ${f.family}`].filter(Boolean).join(' ');
  return `text ${JSON.stringify(item.text)} ${shownNumber(item.x)},${shownNumber(item.y)} ${font} ${colorText(item.color)}`;
}

/* A rectangle with no area, like the side of a border on a box where only the borders are left. */
function drawsNothing(line: string): boolean {
  return /^rect \S+ (?:0×|\S+×0 )/.test(line);
}

/* The page's display list: boxes and lines are the reference ones, and only paint is P's. */
function paintedIn(P: TestPieces, html: string): string[] {
  const r = render(html, WEBKIT_WIDTH, __reference);
  return P.paint(r.root).map(shownItem);
}

/* The display list of the page built entirely with P's pieces. Serves the checkpoints before
   painting, to show with which font and color each piece of text gets there. */
function drawnIn(P: TestPieces, html: string): string[] {
  return render(html, WEBKIT_WIDTH, P).display.map(shownItem);
}

/* The pages WebKit drew, painted with P's paint and with the reference one: the first difference
   becomes a step. A reference rectangle with no area may be missing from P's list, because the
   pixels are the same. The reference passed WebKit's pixels in tools/browser/paint.swift. */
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

/* The element under each point, with the link above it when there is one: "x,y p#a" or "x,y b →
   page.html". */
function hitsIn(P: TestPieces, html: string, points: [number, number][]): string[] {
  const r = render(html, WEBKIT_WIDTH, __reference);
  return points.map(([x, y]) => {
    const el = P.hitTest(r.root, x, y);
    const href = el ? P.linkAt(el) : null;
    return `${x},${y} ${el ? elementLabel(el) : 'null'}${href !== null ? ' → ' + href : ''}`;
  });
}

/* Only the link, starting from the element with the given id. */
function linkFrom(P: TestPieces, html: string, id: string): string | null {
  return P.linkAt(byId(pageOf(html).document, id));
}

/* A URL in parts, as the tests show it, or null. */
function urlParts(P: TestPieces, input: string, base: string | null = null): string[] | null {
  const b = base === null ? null : P.parseURL(base, null);
  const u = P.parseURL(input, b);
  if (!u) return null;
  return [`scheme ${u.scheme}`, `host ${u.host}`, `port ${u.port}`, `path ${JSON.stringify(u.path)}`, `query ${JSON.stringify(u.query)}`, `fragment ${JSON.stringify(u.fragment)}`];
}

/* The URL resolved and written back, or null. */
function resolved(P: TestPieces, input: string, base: string | null = null): string | null {
  const b = base === null ? null : P.parseURL(base, null);
  const u = P.parseURL(input, b);
  return u ? P.serializeURL(u) : null;
}

/* A sequence of steps on a new History ("visit a", "back", "forward"), and the state after each
   one: the current address and whether it can go back and forward. back and forward return the
   current address; when they return something else, it appears alongside. */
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
