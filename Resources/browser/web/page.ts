/* O Navegador de bolso: a página que o laboratório abre. À esquerda, o motor do curso (as peças de
   referência, ou as do aluno no lugar delas) desenha a página num canvas; à direita, o mesmo HTML
   num iframe, desenhado pelo WebKit na mesma largura. O site vem do app, num mapa de nome para
   HTML; a navegação, o histórico e os cliques usam as peças. O estado vai para o painel do app por
   webkit.messageHandlers.browser. */

type Pages = Record<string, string>;

type BlockLines = { block: string; lines: string[] };

type SelectedState = {
  label: string;
  rules: { origin: string; selector: string; specificity: string; declarations: string[] }[];
  declared: string[];
  computed: [string, string][];
};

type BrowserState = {
  url: string;
  title: string;
  canBack: boolean;
  canForward: boolean;
  crash: string | null;
  tokens: string[];
  dom: string[];
  boxes: string[];
  lines: BlockLines[];
  diffs: string[] | null;
  selected: SelectedState | null;
};

const __page = (() => {
  const P: TestPieces = __pieces;
  const HOME = 'http://pocket.test/index.html';
  const GAP = 16;
  const canvas = document.getElementById('canvas') as HTMLCanvasElement;
  const frame = document.getElementById('frame') as HTMLIFrameElement;
  const mineSheet = document.getElementById('mine-sheet') as HTMLElement;
  const truthSheet = document.getElementById('truth-sheet') as HTMLElement;
  const crashBox = document.getElementById('crash') as HTMLElement;
  const verdict = document.getElementById('verdict') as HTMLElement;

  let pages: Pages = {};
  let lang = 'en';
  let history: History | null = null;
  let url = '';
  let html = '';
  let width = 0;
  let rendered: Rendered | null = null;
  let crash: string | null = null;
  let diffs: string[] | null = null;
  // O elemento escolhido, pelo caminho de índices desde o html: o mesmo nos dois lados quando as
  // árvores batem, e o que sobrevive a um novo layout.
  let selectedPath: number[] | null = null;
  // Cada carga do iframe é de uma página; a que chega atrasada é descartada.
  let loads = 0;

  const t = (en: string, pt: string) => (lang === 'pt' ? pt : en);

  function post(extra: Partial<BrowserState> = {}) {
    const state: BrowserState = {
      url,
      title: titleOf(),
      canBack: !!history?.canGoBack,
      canForward: !!history?.canGoForward,
      crash,
      tokens: rendered ? rendered.tokens.slice(0, 4000).map(shownToken) : [],
      dom: rendered ? domLines(rendered.document) : [],
      boxes: rendered ? boxTree(rendered.root) : [],
      lines: rendered ? linesOf(rendered.root) : [],
      diffs,
      selected: selectedState(),
      ...extra,
    };
    (window as any).webkit?.messageHandlers?.browser?.postMessage(JSON.parse(JSON.stringify(state)));
  }

  function failed(error: unknown): string {
    const e = error as any;
    const where = typeof e?.stack === 'string' ? e.stack.split('\n').find((l: string) => l.includes('user/')) : null;
    return String(e?.name ?? 'Error') + ': ' + String(e?.message ?? e) + (where ? '\n' + where.trim() : '');
  }

  /* ---------- Endereços ---------- */

  // O HTML de um endereço: uma página do site, a página de não encontrado, ou a que diz que o
  // navegador de bolso só abre o site de bolso.
  function fetchPage(address: string): string {
    const record = P.parseURL(address, null);
    if (!record || (record.scheme !== 'http' && record.scheme !== 'https') || record.host !== 'pocket.test') {
      return pages['offline.html'] ?? '';
    }
    const name = record.path.join('/') || 'index.html';
    return pages[name] ?? pages['not-found.html'] ?? '';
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
      history!.visit(next);
      show(next);
    } catch (e) {
      crash = failed(e);
      post();
    }
  }

  function move(step: () => string | null) {
    try {
      const next = step();
      if (next) show(next);
    } catch (e) {
      crash = failed(e);
      post();
    }
  }

  function show(address: string) {
    url = address;
    html = fetchPage(address);
    selectedPath = null;
    layout(true);
  }

  /* ---------- Os dois lados ---------- */

  function paneWidth(): number {
    return Math.max(160, Math.floor((document.documentElement.clientWidth - GAP * 3) / 2));
  }

  function layout(scrollToTop: boolean) {
    width = paneWidth();
    diffs = null;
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
    frame.onload = () => { if (load === loads) measured(scrollToTop); };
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
    c.fillStyle = 'white';
    c.fillRect(0, 0, width, height);
    if (!rendered) return;
    // Como o WebKit ao pintar: as bordas de um retângulo vão para o pixel inteiro (da tela) mais
    // próximo, e a linha de base do texto também; na horizontal o texto fica onde está.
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

  // O iframe terminou: a altura, a foto do WebKit, as diferenças e os cliques do lado dele.
  function measured(scrollToTop: boolean) {
    const doc = frame.contentDocument;
    if (!doc) return;
    frame.style.height = doc.documentElement.scrollHeight + 'px';
    const tall = Math.max(contentHeight(), doc.documentElement.scrollHeight);
    mineSheet.style.height = truthSheet.style.height = tall + 'px';
    doc.addEventListener('click', event => {
      const target = event.target as Element | null;
      const link = target?.closest?.('a[href]');
      event.preventDefault();
      if (link && !event.altKey) go(link.getAttribute('href') ?? '');
      else select(target ? pathOfDom(target.nodeType === 1 ? target : target.parentElement!) : null);
    });
    if (rendered) {
      try {
        diffs = webkitDifferences(html, webkitTruth(doc, frame.contentWindow, width, WEBKIT_PROPS), P, false, width).errs;
      } catch (e) {
        diffs = [failed(e)];
      }
    }
    setVerdict();
    if (pendingSelector) selectFirst(pendingSelector);
    mark();
    if (scrollToTop) scrollToFragment();
    post();
  }

  function setVerdict() {
    if (!rendered) {
      verdict.textContent = t('Did not render', 'Não desenhou');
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
    const target = id ? frame.contentDocument?.getElementById(decodeURIComponent(id)) : null;
    const top = target ? target.getBoundingClientRect().top + truthSheet.offsetTop - 34 : 0;
    window.scrollTo(0, Math.max(0, top));
  }

  /* ---------- Escolher um elemento ---------- */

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
    mark();
    post();
  }

  // O primeiro elemento que casa com o seletor, no lado do WebKit. Pedido antes de a página
  // terminar de carregar, espera por ela (`-view style` na linha de comando).
  let pendingSelector: string | null = null;
  function selectFirst(selector: string) {
    const el = frame.contentDocument?.querySelector(selector);
    pendingSelector = el ? null : selector;
    if (el) select(pathOfDom(el));
  }

  // Os retângulos de um elemento no motor: o bloco inteiro, ou, em linha, os pedaços nas linhas.
  function rectOf(el: ElementNode): { x: number; y: number; width: number; height: number } | null {
    const rects: { x: number; y: number; width: number; height: number }[] = [];
    const inside = (n: DomNode | null | undefined): boolean => {
      for (let p: ParentNode | null = n?.parent ?? null; p; p = p.parent) if (p === el) return true;
      return false;
    };
    const walk = (box: Box) => {
      if (box.node === el && box.kind === 'block') rects.push(box);
      for (const line of box.lines) {
        for (const r of line.inlines) if (r.box.node === el) rects.push(r);
        for (const f of line.fragments) {
          if (inside(f.box.node as DomNode)) {
            const m = fontMetrics(f.font);
            rects.push({ x: f.x, y: f.baseline - m.ascent, width: f.width, height: m.ascent + m.descent });
          }
        }
      }
      box.children.forEach(walk);
    };
    if (rendered) walk(rendered.root);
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

  function mark() {
    const el = selectedPath ? elementAt(selectedPath) : null;
    place('mine-mark', el ? rectOf(el) : null);
    const dom = selectedPath ? domAt(selectedPath) : null;
    const r = dom?.getBoundingClientRect();
    place('truth-mark', r && (r.width || r.height) ? r : null);
  }

  canvas.addEventListener('click', event => {
    if (!rendered) return;
    const r = canvas.getBoundingClientRect();
    try {
      const el = P.hitTest(rendered.root, Math.floor(event.clientX - r.left), Math.floor(event.clientY - r.top));
      const href = P.linkAt(el);
      if (href !== null && !event.altKey) go(href);
      else select(el ? pathOf(el) : null);
    } catch (e) {
      crash = failed(e);
      post();
    }
  });

  // A mãozinha sobre um link, achado pelas peças, como o clique.
  let hoverFrame = 0;
  canvas.addEventListener('mousemove', event => {
    cancelAnimationFrame(hoverFrame);
    hoverFrame = requestAnimationFrame(() => {
      if (!rendered) return;
      const r = canvas.getBoundingClientRect();
      try {
        const href = P.linkAt(P.hitTest(rendered.root, Math.floor(event.clientX - r.left), Math.floor(event.clientY - r.top)));
        canvas.style.cursor = href !== null ? 'pointer' : 'default';
      } catch {
        canvas.style.cursor = 'default';
      }
    });
  });

  let resizing = 0;
  window.addEventListener('resize', () => {
    clearTimeout(resizing);
    resizing = setTimeout(() => {
      if (paneWidth() !== width) {
        const keep = selectedPath;
        layout(false);
        selectedPath = keep;
      }
    }, 120) as unknown as number;
  });

  /* ---------- O que vai para o painel ---------- */

  function titleOf(): string {
    const title = rendered ? elementsOf(rendered.document).find(el => el.tag === 'title') : null;
    return (title ? textContent(title).trim() : '') || url;
  }

  const round = (v: number) => String(Math.round(v * 100) / 100);

  // A árvore como nos testes, um nó por linha; o texto entre aspas com as quebras escapadas, para
  // um nó só de espaço e quebra de linha aparecer, e numa linha só.
  function domLines(doc: DocumentNode): string[] {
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
    return out.slice(0, 4000);
  }

  function boxTree(root: Box): string[] {
    const out: string[] = [];
    const walk = (box: Box, depth: number) => {
      const pad = '  '.repeat(depth);
      if (box.kind === 'block' || box.kind === 'anonymous') {
        out.push(`${pad}${boxLabel(box)}  ${round(box.x)}, ${round(box.y)}  ${round(box.width)} × ${round(box.height)}`);
      } else {
        out.push(`${pad}${boxLabel(box)}  ${box.kind}`);
      }
      box.children.forEach(child => walk(child, depth + 1));
    };
    walk(root, 0);
    return out.slice(0, 4000);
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
    const label = el.tag + (el.attrs.id ? '#' + el.attrs.id : '') + (el.attrs.class ? '.' + el.attrs.class.trim().split(/\s+/).join('.') : '');
    const rules: SelectedState['rules'] = [];
    try {
      for (const sheet of rendered.sheets) {
        for (const rule of sheet.rules) {
          const selectors = P.parseSelectors(rule.prelude);
          const hits = selectors ? selectors.filter(s => P.matches(el, s)) : [];
          if (!hits.length) continue;
          const best = hits.map(s => s.specificity).sort((a, b) => b[0] - a[0] || b[1] - a[1] || b[2] - a[2])[0];
          rules.push({
            origin: sheet.origin,
            selector: cssText(rule.prelude),
            specificity: best.join(','),
            declarations: rule.declarations.map(d => `${d.name}: ${cssText(d.value)}${d.important ? ' !important' : ''}`),
          });
        }
      }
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
      try {
        history = new P.History();
      } catch (e) {
        crash = failed(e);
        history = new __reference.History();
      }
      go(address || HOME);
    },
    go,
    back: () => move(() => history!.back()),
    forward: () => move(() => history!.forward()),
    reload: () => { if (url) show(url); },
    home: () => go(HOME),
    select: (path: number[] | null) => select(path),
    selectFirst,
  };
})();
