/* The pocket Browser: the page the lab opens. On the left, the course's engine (the reference
   pieces, or the learner's in their place) draws the page on a canvas; on the right, the same HTML
   in an iframe, drawn by WebKit at the same width. The site comes from the app, as a map from name
   to HTML; navigation, history and clicks use the pieces. The state goes to the app panel through
   webkit.messageHandlers.browser. */

type Pages = Record<string, string>;

/* A tree node or a box, depth first: the panel draws the stems from `depth`. Everything goes out as
   text, because the pieces are the learner's: a NaN or a missing field would become null in the
   JSON, and the panel would reject the whole state. */
type DOMRow = { depth: number; kind: string; text: string; attrs: { name: string; value: string }[]; path: string | null };
type BoxRow = { depth: number; kind: string; label: string; frame: { x: string; y: string; width: string; height: string } | null; path: string | null };

type BlockLines = { block: string; lines: string[] };

type SelectedState = {
  label: string;
  rules: { origin: string; selector: string; specificity: string; declarations: string[] }[];
  declared: string[];
  computed: [string, string][];
};

/* A WebKit difference as the panel shows it: without the rectangles, which only the page draws, and
   with the element's name and only the measures that change. */
type ShownDifference = { text: string; subject: string; mineValue: string; webkitValue: string };

type BrowserState = {
  url: string;
  title: string;
  canBack: boolean;
  canForward: boolean;
  crash: string | null;
  tokens: string[];
  dom: DOMRow[];
  boxes: BoxRow[];
  lines: BlockLines[];
  diffs: ShownDifference[] | null;
  /* The chosen difference, by its index in diffs. */
  focus: number | null;
  overlay: boolean;
  selected: SelectedState | null;
  /* The row of the chosen element in dom and in boxes. */
  domRow: number | null;
  boxRow: number | null;
};

const round = (v: number) => String(Math.round(v * 100) / 100);

// The text goes in quotes with the line breaks escaped, so that a node of only spaces and line
// breaks shows up. `path` is that of the element the row selects: for a text or a comment, the one
// that contains it.
function domRows(doc: DocumentNode): DOMRow[] {
  const out: DOMRow[] = [];
  const walk = (node: DomNode, depth: number, path: string | null) => {
    if (node.kind === 'element') {
      const attrs = Object.keys(node.attrs).map(name => ({ name, value: JSON.stringify(String(node.attrs[name])) }));
      out.push({ depth, kind: node.kind, text: String(node.tag), attrs, path });
      childPaths(node, path).forEach(([child, at]) => walk(child, depth + 1, at));
    } else {
      out.push({ depth, kind: String(node.kind), text: node.kind === 'text' ? JSON.stringify(String(node.data)) : String(node.data), attrs: [], path });
    }
  };
  childPaths(doc, null).forEach(([child, at]) => walk(child, 0, at));
  return out.slice(0, 4000);
}

// The children with each one's path. The html one is empty, and the others count only elements.
function childPaths(node: ParentNode, path: string | null): [DomNode, string | null][] {
  let k = 0;
  return node.children.map(child => {
    if (child.kind !== 'element') return [child, path];
    return [child, path === null ? '' : (path && path + '.') + k++];
  });
}

function pathsOf(doc: DocumentNode): Map<unknown, string> {
  const out = new Map<unknown, string>();
  const walk = (node: ParentNode, path: string | null) => childPaths(node, path).forEach(([child, at]) => {
    if (at !== null) out.set(child, at);
    if (child.kind === 'element') walk(child, at);
  });
  walk(doc, null);
  return out;
}

function boxRows(root: Box, paths = new Map<unknown, string>()): BoxRow[] {
  const out: BoxRow[] = [];
  const walk = (box: Box, depth: number, around: string | null) => {
    const path = paths.get(box.node) ?? around;
    const placed = box.kind === 'block' || box.kind === 'anonymous';
    out.push({
      depth,
      kind: String(box.kind),
      label: boxLabel(box),
      frame: placed ? { x: round(box.x), y: round(box.y), width: round(box.width), height: round(box.height) } : null,
      path,
    });
    box.children.forEach(child => walk(child, depth + 1, path));
  };
  walk(root, 0, null);
  return out.slice(0, 4000);
}

// The row of a node in domRows or boxRows: its position in the same depth-first order.
function rowOf<N>(roots: N[], children: (node: N) => N[], chosen: (node: N) => boolean): number | null {
  let row = 0, found: number | null = null;
  const walk = (node: N) => {
    if (found === null && chosen(node)) found = row;
    row++;
    children(node).forEach(walk);
  };
  roots.forEach(walk);
  return found;
}

function domRowOf(doc: DocumentNode, el: ElementNode): number | null {
  return rowOf<DomNode>(doc.children, n => (n.kind === 'element' ? n.children : []), n => n === el);
}

function boxRowOf(root: Box, el: ElementNode): number | null {
  return rowOf<Box>([root], b => b.children, b => b.node === el);
}

/* The measures that change between two rectangles, with each one's name. */
function changed(mine: number[], webkit: number[], width: string, height: string): [string, string] {
  const names = ['x', 'y', width, height];
  const differ = names.map((_, k) => k).filter(k => Math.abs(mine[k] - webkit[k]) > 0.02);
  const shown = (r: number[]) => differ.map(k => `${names[k]} ${round(r[k])}`).join('  ');
  return [shown(mine), shown(webkit)];
}

/* The judge writes `box p@1.1.1` and lists of numbers; the panel says `box p.lead` and what changed. */
function shownDifference(f: Finding, label: (path: string) => string | null, t: (en: string, pt: string) => string): ShownDifference {
  const named = (text: string) => text.replace(/[\w-]+@([\d.]*)/g, (all, path) => label(path) ?? all);
  const shown = { text: f.text, subject: named(f.subject), mineValue: named(f.mineValue), webkitValue: named(f.webkitValue) };
  const kind = /^(box|inline|text) /.exec(f.subject)?.[1];
  if (!kind || !f.mineRects.length || !f.webkitRects.length || f.subject === 'text nodes') return shown;
  const width = t('width', 'largura'), height = t('height', 'altura');
  if (kind !== 'text') {
    [shown.mineValue, shown.webkitValue] = changed(f.mineRects[0], f.webkitRects[0], width, height);
    return shown;
  }
  const words = (f.words ?? '').trim().replace(/\s+/g, ' ');
  shown.subject = 'text ' + JSON.stringify(words.length > 32 ? words.slice(0, 32).trimEnd() + '…' : words);
  const lines = (n: number) => (n === 1 ? t('1 line', '1 linha') : t(`${n} lines`, `${n} linhas`));
  if (f.mineRects.length !== f.webkitRects.length) {
    [shown.mineValue, shown.webkitValue] = [lines(f.mineRects.length), lines(f.webkitRects.length)];
    return shown;
  }
  const rows = f.mineRects.map((r, k) => [k + 1, ...changed(r, f.webkitRects[k], width, height)] as const).filter(r => r[1]);
  const row = (k: number, value: string) => (f.mineRects.length > 1 ? t('line', 'linha') + ` ${k}: ` : '') + value;
  shown.mineValue = rows.map(r => row(r[0], r[1])).join('\n');
  shown.webkitValue = rows.map(r => row(r[0], r[2])).join('\n');
  return shown;
}

const __page = (() => {
  const P: TestPieces = __pieces;
  const HOME = 'http://pocket.test/index.html';
  const GAP = 16;
  // The same width as in browser.css at which one side shows at a time.
  const narrow = window.matchMedia('(max-width: 520px)');
  const panes = document.getElementById('panes') as HTMLElement;
  const canvas = document.getElementById('canvas') as HTMLCanvasElement;
  const frame = document.getElementById('frame') as HTMLIFrameElement;
  const mineSheet = document.getElementById('mine-sheet') as HTMLElement;
  const truthSheet = document.getElementById('truth-sheet') as HTMLElement;
  const crashBox = document.getElementById('crash') as HTMLElement;
  const verdict = document.getElementById('verdict') as HTMLElement;
  const mineDiffs = document.getElementById('mine-diffs') as HTMLElement;
  const truthDiffs = document.getElementById('truth-diffs') as HTMLElement;

  let pages: Pages = {};
  let lang = 'en';
  let history: History | null = null;
  let url = '';
  // Where the page was in each history entry, and whether the open one has already reached its place.
  let scrolls: number[] = [];
  let settled = false;
  let html = '';
  let width = 0;
  let rendered: Rendered | null = null;
  let crash: string | null = null;
  let diffs: Finding[] | null = null;
  // The overlay: each difference outlined on both sides. The chosen one also gets, dashed, the
  // place the other side gave to the same thing.
  let overlay = true;
  let focused: number | null = null;
  // The chosen element, by the path of indices from html: the same on both sides when the trees
  // match, and what survives a new layout.
  let selectedPath: number[] | null = null;
  // A piece that never finishes stops responding to the pointer until the next layout.
  let hoverStopped = false;
  // Each iframe load is for one page; one that arrives late is discarded.
  let loads = 0;

  const t = (en: string, pt: string) => (lang === 'pt' ? pt : en);

  function post(extra: Partial<BrowserState> = {}) {
    const chosen = selectedPath ? elementAt(selectedPath) : null;
    const state: BrowserState = {
      url,
      title: titleOf(),
      canBack: !!history?.canGoBack,
      canForward: !!history?.canGoForward,
      crash,
      tokens: rendered ? rendered.tokens.slice(0, 4000).map(shownToken) : [],
      dom: rendered ? domRows(rendered.document) : [],
      boxes: rendered ? boxRows(rendered.root, pathsOf(rendered.document)) : [],
      lines: rendered ? linesOf(rendered.root) : [],
      diffs: diffs && diffs.map(f => shownDifference(f, labelAt, t)),
      focus: focused,
      overlay,
      selected: selectedState(),
      domRow: rendered && chosen ? domRowOf(rendered.document, chosen) : null,
      boxRow: rendered && chosen ? boxRowOf(rendered.root, chosen) : null,
      ...extra,
    };
    (window as any).webkit?.messageHandlers?.browser?.postMessage(JSON.parse(JSON.stringify(state)));
  }

  function failed(error: unknown): string {
    const e = error as any;
    // A loop's deadline already says which piece it was in.
    if (e?.name === 'PieceTimeout') return e.message;
    const where = typeof e?.stack === 'string' ? e.stack.split('\n').find((l: string) => l.includes('user/')) : null;
    return String(e?.name ?? 'Error') + ': ' + String(e?.message ?? e) + (where ? '\n' + where.trim() : '');
  }

  /* ---------- Addresses ---------- */

  // The HTML of an address: a site page, the not-found page, or the one that says the pocket
  // browser only opens the pocket site.
  function fetchPage(address: string): string {
    const record = P.parseURL(address, null);
    if (!record || (record.scheme !== 'http' && record.scheme !== 'https') || record.host !== 'pocket.test') {
      return pages['offline.html'] ?? '';
    }
    const name = record.path.join('/') || 'index.html';
    return pages[name] ?? pages['not-found.html'] ?? '';
  }

  // In the address bar, `exemplo.com` is a site, as in every browser; in a link it would be a sibling page.
  function open(typed: string) {
    const host = /^(?:[a-z0-9-]+\.)+([a-z]{2,})(?=[:\/?#]|$)/i.exec(typed);
    go(host && host[1].toLowerCase() !== 'html' ? 'http://' + typed : typed);
  }

  function go(input: string) {
    try {
      const base = url ? P.parseURL(url, null) : null;
      const record = P.parseURL(input, base);
      if (!record) {
        crash = t(`Not an address: ${input}`, `Não é um endereço: ${input}`);
        post();
        return;
      }
      const next = P.serializeURL(record);
      keepScroll();
      history!.visit(next);
      scrolls = scrolls.slice(0, history!.index);
      show(next);
    } catch (e) {
      crash = failed(e);
      post();
    }
  }

  function move(step: () => string | null) {
    try {
      keepScroll();
      const next = step();
      if (next) show(next, scrolls[history!.index]);
    } catch (e) {
      crash = failed(e);
      post();
    }
  }

  function keepScroll() {
    if (settled) scrolls[history!.index] = window.scrollY;
  }

  function show(address: string, top?: number) {
    settled = false;
    url = address;
    html = fetchPage(address);
    selectedPath = null;
    focused = null;
    layout(() => (top === undefined ? scrollToFragment() : window.scrollTo(0, top)));
  }

  /* ---------- The two sides ---------- */

  function paneWidth(): number {
    const room = document.documentElement.clientWidth;
    return Math.max(160, narrow.matches ? room - GAP * 2 : Math.floor((room - GAP * 3) / 2));
  }

  // `arrive` takes the page to its place once both sides have a height; a new layout of the same
  // page does not.
  function layout(arrive?: () => void) {
    width = paneWidth();
    diffs = null;
    focused = null;
    hoverStopped = false;
    drawDiffs();
    try {
      rendered = render(html, width, P);
      crash = null;
    } catch (e) {
      rendered = null;
      crash = failed(e);
    }
    crashBox.hidden = !crash;
    crashBox.textContent = crash ?? '';
    paint();
    setVerdict();
    const load = ++loads;
    frame.onload = () => { if (load === loads) measured(arrive); };
    frame.style.width = width + 'px';
    frame.style.height = '150px';
    frame.srcdoc = html;
    post();
  }

  function contentHeight(): number {
    if (!rendered) return 200;
    const root = rendered.root;
    return Math.ceil(root.y + root.height + root.margin.bottom);
  }

  function paint() {
    const dpr = window.devicePixelRatio || 1;
    const height = Math.max(contentHeight(), 1);
    canvas.width = Math.ceil(width * dpr);
    canvas.height = Math.ceil(height * dpr);
    canvas.style.width = width + 'px';
    canvas.style.height = height + 'px';
    const c = canvas.getContext('2d')!;
    c.setTransform(dpr, 0, 0, dpr, 0, 0);
    c.fillStyle = rendered ? colorText(canvasColor(rendered.root)) : 'white';
    c.fillRect(0, 0, width, height);
    if (!rendered) return;
    // Like WebKit when painting: a rectangle's edges go to the nearest whole (screen) pixel, and so
    // does the text baseline; horizontally the text stays where it is.
    const snap = (v: number) => Math.round(v * dpr) / dpr;
    for (const item of rendered.display) {
      c.fillStyle = `rgba(${item.color[0]}, ${item.color[1]}, ${item.color[2]}, ${item.color[3]})`;
      if (item.type === 'rect') {
        const x0 = snap(item.x), y0 = snap(item.y);
        c.fillRect(x0, y0, snap(item.x + item.width) - x0, snap(item.y + item.height) - y0);
      } else {
        c.font = `${item.font.style} ${item.font.weight} ${item.font.size}px ${item.font.family}`;
        c.fillText(item.text, item.x, snap(item.y));
      }
    }
  }

  // The iframe is done: the height, the WebKit snapshot, the differences and the clicks on its side.
  function measured(arrive?: () => void) {
    const doc = frame.contentDocument;
    if (!doc) return;
    frame.style.height = doc.documentElement.scrollHeight + 'px';
    const tall = Math.max(contentHeight(), doc.documentElement.scrollHeight);
    mineSheet.style.height = truthSheet.style.height = tall + 'px';
    doc.addEventListener('click', event => {
      const target = event.target as Element | null;
      const link = target?.closest?.('a[href]');
      event.preventDefault();
      const difference = differenceAt('webkit', event.clientX, event.clientY);
      if (link && !event.altKey) go(link.getAttribute('href') ?? '');
      else if (difference !== null) focus(difference, false);
      else select(target ? pathOfDom(target.nodeType === 1 ? target : target.parentElement!) : null);
    });
    if (rendered) {
      try {
        diffs = webkitDifferences(html, webkitTruth(doc, frame.contentWindow, width, WEBKIT_PROPS), P, false, width).found;
      } catch (e) {
        const text = failed(e);
        if ((e as any)?.name === 'PieceTimeout') { crash = text; hoverStopped = true; }
        else diffs = [{ text, subject: text, mineValue: '', webkitValue: '', path: null, mineRects: [], webkitRects: [], point: null, words: null }];
      }
    }
    setVerdict();
    drawDiffs();
    if (pendingSelector) selectFirst(pendingSelector);
    mark();
    arrive?.();
    settled = true;
    post();
  }

  function setVerdict() {
    if (!rendered) {
      verdict.textContent = t('Did not render', 'Não desenhou');
      verdict.className = 'differ';
    } else if (diffs === null && crash) {
      verdict.textContent = t('A piece stopped', 'Uma peça parou');
      verdict.className = 'differ';
    } else if (diffs === null) {
      verdict.textContent = t('Comparing…', 'Comparando…');
      verdict.className = '';
    } else if (diffs.length === 0) {
      verdict.textContent = t('Same as WebKit', 'Igual ao WebKit');
      verdict.className = 'same';
    } else {
      verdict.textContent = diffs.length === 1 ? t('1 difference', '1 diferença') : t(`${diffs.length} differences`, `${diffs.length} diferenças`);
      verdict.className = 'differ';
    }
  }

  function scrollToFragment() {
    const record = (() => { try { return P.parseURL(url, null); } catch { return null; } })();
    const id = record?.fragment;
    // A stray % in the fragment cannot be decoded; then the text as it came is used.
    const decoded = (() => { try { return decodeURIComponent(id ?? ''); } catch { return id ?? ''; } })();
    const target = id ? frame.contentDocument?.getElementById(decoded) : null;
    const top = target ? target.getBoundingClientRect().top + truthSheet.offsetTop - 34 : 0;
    window.scrollTo(0, Math.max(0, top));
  }

  /* ---------- Choosing an element ---------- */

  function pathOf(el: ElementNode): number[] {
    const out: number[] = [];
    for (let n: ElementNode = el; n.parent && n.parent.kind === 'element'; n = n.parent) {
      out.unshift(n.parent.children.filter(c => c.kind === 'element').indexOf(n));
    }
    return out;
  }

  function pathOfDom(el: Element): number[] {
    const out: number[] = [];
    for (let n: Element = el; n.parentElement; n = n.parentElement) out.unshift([...n.parentElement.children].indexOf(n));
    return out;
  }

  function elementAt(path: number[]): ElementNode | null {
    if (!rendered) return null;
    let el = rendered.document.children.find(n => n.kind === 'element') as ElementNode | undefined;
    for (const k of path) {
      el = el?.children.filter(c => c.kind === 'element')[k] as ElementNode | undefined;
    }
    return el ?? null;
  }

  function domAt(path: number[]): Element | null {
    let el: Element | null = frame.contentDocument?.documentElement ?? null;
    for (const k of path) el = el?.children[k] ?? null;
    return el;
  }

  function select(path: number[] | null) {
    selectedPath = path;
    focused = null;
    drawDiffs();
    mark();
    post();
  }

  // The first element that matches the selector, on the WebKit side. Requested before the page
  // finishes loading, it waits for it (`-view style` on the command line).
  let pendingSelector: string | null = null;
  function selectFirst(selector: string) {
    const el = frame.contentDocument?.querySelector(selector);
    pendingSelector = el ? null : selector;
    if (el) select(pathOfDom(el));
  }

  // The rectangles of an element in the engine: the whole block, or, when inline, the pieces on the lines.
  function rectOf(el: ElementNode): { x: number; y: number; width: number; height: number } | null {
    type Rect = { x: number; y: number; width: number; height: number };
    // A block has its box, as in getBoundingClientRect: overflowing text does not widen it.
    const blocks: Rect[] = [], parts: Rect[] = [];
    const inside = (n: DomNode | null | undefined): boolean => {
      for (let p: ParentNode | null = n?.parent ?? null; p; p = p.parent) if (p === el) return true;
      return false;
    };
    const walk = (box: Box) => {
      if (box.node === el && box.kind === 'block') blocks.push(box);
      for (const line of box.lines) {
        for (const r of line.inlines) if (r.box.node === el) parts.push(r);
        for (const f of line.fragments) {
          if (inside(f.box.node as DomNode)) {
            const m = fontMetrics(f.font);
            parts.push({ x: f.x, y: f.baseline - m.ascent, width: f.width, height: m.ascent + m.descent });
          }
        }
      }
      box.children.forEach(walk);
    };
    if (rendered) walk(rendered.root);
    const rects = blocks.length ? blocks : parts;
    if (!rects.length) return null;
    const x = Math.min(...rects.map(r => r.x)), y = Math.min(...rects.map(r => r.y));
    return { x, y, width: Math.max(...rects.map(r => r.x + r.width)) - x, height: Math.max(...rects.map(r => r.y + r.height)) - y };
  }

  function place(id: string, r: { x: number; y: number; width: number; height: number } | null) {
    const mark = document.getElementById(id) as HTMLElement;
    mark.hidden = !r;
    if (!r) return;
    Object.assign(mark.style, { left: r.x + 'px', top: r.y + 'px', width: Math.max(r.width, 2) + 'px', height: Math.max(r.height, 2) + 'px' });
  }

  // With a chosen difference drawn, its outline already shows the element: the blue one would cover
  // it.
  function mark() {
    const shown = overlay && focused !== null ? null : selectedPath;
    const el = shown ? elementAt(shown) : null;
    place('mine-mark', el ? rectOf(el) : null);
    const dom = shown ? domAt(shown) : null;
    const r = dom?.getBoundingClientRect();
    place('truth-mark', r && (r.width || r.height) ? r : null);
  }

  /* ---------- The differences over the page ---------- */

  type Side = 'mine' | 'webkit';
  const own = (f: Finding, side: Side) => (side === 'mine' ? f.mineRects : f.webkitRects);
  const other = (f: Finding, side: Side) => (side === 'mine' ? f.webkitRects : f.mineRects);
  const sameRect = (a: number[], b: number[]) => a.every((v, k) => Math.abs(v - b[k]) < 0.5);
  const POINT = 5;

  function box(layer: HTMLElement, r: number[], kind: string) {
    const div = document.createElement('div');
    div.className = 'diff ' + kind;
    Object.assign(div.style, { left: r[0] + 'px', top: r[1] + 'px', width: Math.max(r[2], 2) + 'px', height: Math.max(r[3], 2) + 'px' });
    layer.appendChild(div);
  }

  function dot(layer: HTMLElement, p: number[], kind: string) {
    box(layer, [p[0] - POINT, p[1] - POINT, POINT * 2, POINT * 2], 'point ' + kind);
  }

  // Each region only once: several differences of the same element (color, alignment, box) fall on
  // the same rectangle. The chosen one comes last, on top of the others.
  function drawDiffs() {
    mineDiffs.replaceChildren();
    truthDiffs.replaceChildren();
    if (!overlay || !diffs) return;
    for (const [layer, side] of [[mineDiffs, 'mine'], [truthDiffs, 'webkit']] as [HTMLElement, Side][]) {
      const drawn = new Set<string>();
      diffs.forEach((f, i) => {
        if (i === focused) return;
        for (const r of own(f, side)) {
          const key = r.map(v => Math.round(v * 2)).join(',');
          if (!drawn.has(key)) { drawn.add(key); box(layer, r, ''); }
        }
        if (f.point) dot(layer, f.point, '');
      });
      const f = focused === null ? null : diffs[focused];
      if (!f) continue;
      for (const r of own(f, side)) box(layer, r, 'focused');
      for (const r of other(f, side)) if (!own(f, side).some(q => sameRect(q, r))) box(layer, r, 'ghost');
      if (f.point) dot(layer, f.point, 'focused');
    }
  }

  // The difference under a point on one of the sides: the one with the smallest area, so that an
  // element inside another that also differs can be reached.
  function differenceAt(side: Side, x: number, y: number): number | null {
    if (!overlay || !diffs) return null;
    let best: number | null = null, smallest = Infinity;
    diffs.forEach((f, i) => {
      const areas = own(f, side).filter(r => x >= r[0] && x <= r[0] + r[2] && y >= r[1] && y <= r[1] + r[3]).map(r => r[2] * r[3]);
      if (f.point && Math.abs(x - f.point[0]) <= POINT && Math.abs(y - f.point[1]) <= POINT) areas.push(0);
      const area = Math.min(...areas);
      if (area < smallest) { smallest = area; best = i; }
    });
    return best;
  }

  function focus(index: number | null, reveal: boolean) {
    const f = index === null ? null : diffs?.[index];
    focused = f ? index : null;
    if (f?.path !== null && f?.path !== undefined) selectedPath = indices(f.path);
    drawDiffs();
    mark();
    if (f && reveal) revealDifference(f);
    post();
  }

  function indices(path: string): number[] {
    return path ? path.split('.').map(Number) : [];
  }

  function labelAt(path: string): string | null {
    const el = elementAt(indices(path));
    return el && labelOf(el);
  }

  // When requested by the panel, the chosen difference scrolls into view if it is outside it.
  function revealDifference(f: Finding) {
    reveal([...f.mineRects, ...f.webkitRects, ...(f.point ? [[f.point[0], f.point[1], 0, 0]] : [])]);
  }

  // An element chosen in one of the panel's trees. One without a box, like head, is only selected.
  function choose(path: string) {
    select(indices(path));
    const el = elementAt(indices(path));
    const r = el && rectOf(el);
    if (r && (r.width || r.height)) reveal([[r.x, r.y, r.width, r.height]]);
  }

  function reveal(rects: number[][]) {
    if (!rects.length) return;
    const top = Math.min(...rects.map(r => r[1])) + truthSheet.offsetTop;
    const bottom = Math.max(...rects.map(r => r[1] + r[3])) + truthSheet.offsetTop;
    const header = (truthSheet.parentElement!.querySelector('header') as HTMLElement).offsetHeight;
    if (top - header < window.scrollY || bottom > window.scrollY + window.innerHeight) {
      window.scrollTo(0, Math.max(0, top - header - 24));
    }
  }

  canvas.addEventListener('click', event => {
    if (!rendered) return;
    const r = canvas.getBoundingClientRect();
    const x = event.clientX - r.left, y = event.clientY - r.top;
    try {
      const el = P.hitTest(rendered.root, Math.floor(x), Math.floor(y));
      const href = P.linkAt(el);
      const difference = differenceAt('mine', x, y);
      if (href !== null && !event.altKey) go(href);
      else if (difference !== null) focus(difference, false);
      else select(el ? pathOf(el) : null);
    } catch (e) {
      crash = failed(e);
      post();
    }
  });

  // The pointing hand over a link, found by the pieces, like the click.
  let hoverFrame = 0;
  canvas.addEventListener('mousemove', event => {
    cancelAnimationFrame(hoverFrame);
    hoverFrame = requestAnimationFrame(() => {
      // Each movement would wait out the deadline again.
      if (!rendered || hoverStopped) return;
      const r = canvas.getBoundingClientRect();
      try {
        const href = P.linkAt(P.hitTest(rendered.root, Math.floor(event.clientX - r.left), Math.floor(event.clientY - r.top)));
        canvas.style.cursor = href !== null ? 'pointer' : 'default';
      } catch (e) {
        canvas.style.cursor = 'default';
        if ((e as any)?.name !== 'PieceTimeout') return;
        hoverStopped = true;
        crash = failed(e);
        post();
      }
    });
  });

  // The side that shows when only one fits.
  document.getElementById('see-webkit')!.addEventListener('click', () => { panes.dataset.side = 'webkit'; });
  document.getElementById('see-mine')!.addEventListener('click', () => { panes.dataset.side = 'mine'; });

  let resizing = 0;
  window.addEventListener('resize', () => {
    clearTimeout(resizing);
    resizing = setTimeout(() => {
      if (paneWidth() !== width) {
        const keep = selectedPath;
        layout();
        selectedPath = keep;
      }
    }, 120) as unknown as number;
  });

  /* ---------- What goes to the panel ---------- */

  function titleOf(): string {
    const title = rendered ? elementsOf(rendered.document).find(el => el.tag === 'title') : null;
    return (title ? textContent(title).trim() : '') || url;
  }

  function linesOf(root: Box): BlockLines[] {
    const out: BlockLines[] = [];
    const walk = (box: Box) => {
      if (box.lines.length) {
        out.push({
          block: boxLabel(box),
          lines: box.lines.map(l => `${round(l.x)}, ${round(l.y)}  ${round(l.width)} × ${round(l.height)}  ${JSON.stringify(l.fragments.map(f => f.text).join(''))}`),
        });
      }
      box.children.forEach(walk);
    };
    walk(root);
    return out;
  }

  function shownValue(value: unknown): string {
    if (Array.isArray(value) && value.length === 4 && value.every(n => typeof n === 'number')) return colorText(value as Color);
    if (value && typeof value === 'object' && 'factor' in (value as any)) return String((value as any).factor);
    return String(value);
  }

  function selectedState(): SelectedState | null {
    const el = selectedPath ? elementAt(selectedPath) : null;
    if (!el || !rendered) return null;
    const label = labelOf(el);
    const rules: SelectedState['rules'] = [];
    type Matched = { sheet: StyleSheet; specificity: number[]; shown: SelectedState['rules'][number] };
    const matched: Matched[] = [];
    try {
      for (const sheet of rendered.sheets) {
        for (const rule of sheet.rules) {
          const selectors = P.parseSelectors(rule.prelude);
          const hits = selectors ? selectors.filter(s => P.matches(el, s)) : [];
          if (!hits.length) continue;
          const best = hits.map(s => s.specificity).sort((a, b) => b[0] - a[0] || b[1] - a[1] || b[2] - a[2])[0];
          matched.push({ sheet, specificity: best, shown: {
            origin: sheet.origin,
            selector: cssText(rule.prelude),
            specificity: best.join(','),
            declarations: rule.declarations.map(d => `${d.name}: ${cssText(d.value)}${d.important ? ' !important' : ''}`),
          } });
        }
      }
      // In cascade order, the strongest last. The sort is stable: on a tie the sheet order remains.
      const rank = (m: Matched) => (m.sheet.origin === 'agent' ? 0 : 1);
      matched.sort((a, b) => rank(a) - rank(b) || a.specificity[0] - b.specificity[0] ||
        a.specificity[1] - b.specificity[1] || a.specificity[2] - b.specificity[2]);
      rules.push(...matched.map(m => m.shown));
      if (el.attrs.style !== undefined) {
        const inline = P.parseStylesheet(`x{${el.attrs.style}}`)[0];
        if (inline) {
          rules.push({ origin: 'inline', selector: 'style=""', specificity: '', declarations: inline.declarations.map(d => `${d.name}: ${cssText(d.value)}${d.important ? ' !important' : ''}`) });
        }
      }
      const declared = Object.entries(P.cascade(el, rendered.sheets, P)).map(([name, value]) => `${name}: ${cssText(value)}`);
      const style = rendered.styles.get(el);
      const computed = style ? Object.entries(style).map(([name, value]) => [name, shownValue(value)] as [string, string]) : [];
      return { label, rules, declared, computed };
    } catch (e) {
      return { label, rules, declared: [failed(e)], computed: [] };
    }
  }

  return {
    start(site: Pages, language: string, address: string | null, mine: boolean) {
      pages = site;
      lang = language;
      (document.getElementById('mine-title') as HTMLElement).textContent = mine
        ? t('Your pieces', 'As suas peças')
        : t('The course engine', 'O motor do curso');
      (document.getElementById('see-webkit') as HTMLElement).textContent = t('See WebKit', 'Ver o WebKit');
      (document.getElementById('see-mine') as HTMLElement).textContent = mine ? t('See your pieces', 'Ver as suas peças') : t('See the engine', 'Ver o motor');
      try {
        history = new P.History();
      } catch (e) {
        crash = failed(e);
        history = new __reference.History();
      }
      go(address || HOME);
    },
    open,
    back: () => move(() => history!.back()),
    forward: () => move(() => history!.forward()),
    reload: () => { if (url) show(url); },
    home: () => go(HOME),
    select: (path: number[] | null) => select(path),
    selectFirst,
    choose,
    focus: (index: number | null) => focus(index, true),
    setOverlay(on: boolean) {
      overlay = on;
      if (!on) focused = null;
      drawDiffs();
      mark();
      post();
    },
  };
})();
