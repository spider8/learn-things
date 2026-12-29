/* O núcleo do navegador de bolso: o que liga as peças e não é peça do aluno. Os tipos que as peças
   trocam entre si, a medida do texto pelas fontes de bolso, a folha de estilo do agente do
   usuário, o caminho inteiro de uma página até a lista de pintura e as fotos que os testes e o
   laboratório mostram. Roda depois de fonts.ts e antes de pieces.ts. */

/* ---------- HTML ---------- */

type Attr = { name: string; value: string };

type Token =
  | { type: 'doctype'; name: string }
  | { type: 'start'; name: string; attrs: Attr[]; selfClosing: boolean }
  | { type: 'end'; name: string }
  | { type: 'text'; data: string }
  | { type: 'comment'; data: string };

type DocumentNode = { kind: 'document'; children: DomNode[]; parent: null };
type ElementNode = { kind: 'element'; tag: string; attrs: Record<string, string>; children: DomNode[]; parent: ParentNode | null };
type TextNode = { kind: 'text'; data: string; parent: ParentNode | null };
type CommentNode = { kind: 'comment'; data: string; parent: ParentNode | null };
type ParentNode = DocumentNode | ElementNode;
type DomNode = ElementNode | TextNode | CommentNode;

function createDocument(): DocumentNode {
  return { kind: 'document', children: [], parent: null };
}

function createElement(tag: string, attrs: Attr[] = []): ElementNode {
  const map: Record<string, string> = {};
  for (const a of attrs) if (!(a.name in map)) map[a.name] = a.value;
  return { kind: 'element', tag, attrs: map, children: [], parent: null };
}

function createText(data: string): TextNode {
  return { kind: 'text', data, parent: null };
}

function createComment(data: string): CommentNode {
  return { kind: 'comment', data, parent: null };
}

function appendChild(parent: ParentNode, child: DomNode): void {
  child.parent = parent;
  parent.children.push(child);
}

/* A árvore no formato dos testes do html5lib, que é também como o laboratório a mostra:
   uma linha por nó, dois espaços por nível, atributos em ordem alfabética. */
function serializeTree(doc: DocumentNode): string {
  const out: string[] = [];
  const walk = (node: DomNode, depth: number) => {
    const pad = '| ' + '  '.repeat(depth);
    if (node.kind === 'element') {
      out.push(`${pad}<${node.tag}>`);
      for (const name of Object.keys(node.attrs).sort()) out.push(`${pad}  ${name}="${node.attrs[name]}"`);
      for (const child of node.children) walk(child, depth + 1);
    } else if (node.kind === 'text') {
      out.push(`${pad}"${node.data}"`);
    } else {
      out.push(`${pad}<!-- ${node.data} -->`);
    }
  };
  for (const child of doc.children) walk(child, 0);
  return out.join('\n');
}

function elementsOf(root: ParentNode): ElementNode[] {
  const out: ElementNode[] = [];
  const walk = (node: DomNode | DocumentNode) => {
    if (node.kind === 'element') out.push(node);
    if (node.kind === 'element' || node.kind === 'document') node.children.forEach(walk);
  };
  walk(root);
  return out;
}

function textContent(node: DomNode | DocumentNode): string {
  if (node.kind === 'text') return node.data;
  if (node.kind === 'comment') return '';
  return node.children.map(textContent).join('');
}

/* ---------- CSS ---------- */

type CssToken =
  | { type: 'ident' | 'function' | 'at-keyword' | 'string'; value: string }
  | { type: 'hash'; value: string; id: boolean }
  | { type: 'number' | 'percentage'; value: number }
  | { type: 'dimension'; value: number; unit: string }
  | { type: 'delim'; value: string }
  | { type: 'whitespace' | 'colon' | 'semicolon' | 'comma' | '(' | ')' | '[' | ']' | '{' | '}' };

type Declaration = { name: string; value: CssToken[]; important: boolean };
type Rule = { prelude: CssToken[]; declarations: Declaration[] };

/* Um seletor composto (p.nota#a) e o combinador que o liga ao composto à sua esquerda. */
type Compound = { tag: string | null; ids: string[]; classes: string[]; combinator: ' ' | '>' | null };
type Selector = { compounds: Compound[]; specificity: [number, number, number] };

type Origin = 'agent' | 'author' | 'inline';
type StyleSheet = { origin: Origin; rules: Rule[] };

type Color = [number, number, number, number];

type Style = {
  display: 'block' | 'inline' | 'none';
  'margin-top': number | 'auto';
  'margin-right': number | 'auto';
  'margin-bottom': number | 'auto';
  'margin-left': number | 'auto';
  'padding-top': number;
  'padding-right': number;
  'padding-bottom': number;
  'padding-left': number;
  'border-top-width': number;
  'border-right-width': number;
  'border-bottom-width': number;
  'border-left-width': number;
  'border-top-style': 'none' | 'solid';
  'border-right-style': 'none' | 'solid';
  'border-bottom-style': 'none' | 'solid';
  'border-left-style': 'none' | 'solid';
  'border-top-color': Color;
  'border-right-color': Color;
  'border-bottom-color': Color;
  'border-left-color': Color;
  width: number | 'auto' | string;
  height: number | 'auto';
  color: Color;
  'background-color': Color;
  'font-family': string;
  'font-size': number;
  'font-weight': 400 | 700 | 900;
  'font-style': 'normal' | 'italic';
  'line-height': 'normal' | number | { factor: number };
  'text-align': 'left' | 'right' | 'center';
};

/* O texto de uma lista de tokens, como estava, sem os espaços das pontas. */
function cssText(tokens: CssToken[]): string {
  const one = (t: CssToken): string => {
    switch (t.type) {
      case 'ident': return t.value;
      case 'function': return t.value + '(';
      case 'at-keyword': return '@' + t.value;
      case 'string': return JSON.stringify(t.value);
      case 'hash': return '#' + t.value;
      case 'number': return String(t.value);
      case 'percentage': return t.value + '%';
      case 'dimension': return t.value + t.unit;
      case 'delim': return t.value;
      case 'whitespace': return ' ';
      case 'colon': return ':';
      case 'semicolon': return ';';
      case 'comma': return ',';
      default: return t.type;
    }
  };
  return tokens.map(one).join('').trim();
}

const NAMED_COLORS: Record<string, string> = {
  black: '000000', silver: 'c0c0c0', gray: '808080', grey: '808080', white: 'ffffff', maroon: '800000',
  red: 'ff0000', purple: '800080', fuchsia: 'ff00ff', green: '008000', lime: '00ff00', olive: '808000',
  yellow: 'ffff00', navy: '000080', blue: '0000ff', teal: '008080', aqua: '00ffff', orange: 'ffa500',
  brown: 'a52a2a', pink: 'ffc0cb', gold: 'ffd700', crimson: 'dc143c', darkblue: '00008b', darkgreen: '006400',
  darkred: '8b0000', lightgray: 'd3d3d3', lightgrey: 'd3d3d3', whitesmoke: 'f5f5f5', ivory: 'fffff0',
  beige: 'f5f5dc', linen: 'faf0e6', tomato: 'ff6347', steelblue: '4682b4', slategray: '708090',
};

/* Uma cor em tokens: nome, #rgb, #rrggbb, transparent ou currentcolor (que vira null: quem chama
   decide de quem é a cor do texto). undefined quando não é cor. */
function parseColor(tokens: CssToken[]): Color | null | undefined {
  const list = tokens.filter(t => t.type !== 'whitespace');
  if (list.length !== 1) return undefined;
  const t = list[0];
  let hex: string | undefined;
  if (t.type === 'ident') {
    const name = t.value.toLowerCase();
    if (name === 'transparent') return [0, 0, 0, 0];
    if (name === 'currentcolor') return null;
    hex = NAMED_COLORS[name];
  } else if (t.type === 'hash' && /^([0-9a-f]{3}|[0-9a-f]{6})$/i.test(t.value)) {
    hex = t.value.length === 3 ? t.value.replace(/./g, c => c + c) : t.value;
  }
  if (!hex) return undefined;
  const n = parseInt(hex, 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255, 1];
}

function colorText(c: Color): string {
  return c[3] === 1 ? `rgb(${c[0]}, ${c[1]}, ${c[2]})` : `rgba(${c[0]}, ${c[1]}, ${c[2]}, ${c[3]})`;
}

/* O WebKit guarda comprimentos em múltiplos de 1/64 px (LayoutUnit), cortando para baixo. */
function layoutUnit(px: number): number {
  return Math.floor(px * 64 + 1e-7) / 64;
}

/* A folha de estilo do agente do usuário: a parte da do WebKit (html.css) que o curso cobre. */
const AGENT_CSS = `
html, body, div, p, h1, h2, h3, h4, h5, h6, blockquote, address, article, aside, footer, header,
main, nav, section { display: block }
head, style, title, meta, link, base, script { display: none }
body { margin: 8px }
p { margin-top: 1em; margin-bottom: 1em }
blockquote { margin-top: 1em; margin-bottom: 1em; margin-left: 40px; margin-right: 40px }
h1 { font-size: 2em; margin-top: 0.67em; margin-bottom: 0.67em; font-weight: bold }
h2 { font-size: 1.5em; margin-top: 0.83em; margin-bottom: 0.83em; font-weight: bold }
h3 { font-size: 1.17em; margin-top: 1em; margin-bottom: 1em; font-weight: bold }
h4 { margin-top: 1.33em; margin-bottom: 1.33em; font-weight: bold }
h5 { font-size: 0.83em; margin-top: 1.67em; margin-bottom: 1.67em; font-weight: bold }
h6 { font-size: 0.67em; margin-top: 2.33em; margin-bottom: 2.33em; font-weight: bold }
b, strong { font-weight: bolder }
i, em, address { font-style: italic }
a { color: #0000ee }
`;

/* O estilo que o elemento raiz herda: o padrão do WebKit, Times de 16 px. */
const INITIAL_STYLE: Style = {
  display: 'inline',
  'margin-top': 0, 'margin-right': 0, 'margin-bottom': 0, 'margin-left': 0,
  'padding-top': 0, 'padding-right': 0, 'padding-bottom': 0, 'padding-left': 0,
  'border-top-width': 0, 'border-right-width': 0, 'border-bottom-width': 0, 'border-left-width': 0,
  'border-top-style': 'none', 'border-right-style': 'none', 'border-bottom-style': 'none', 'border-left-style': 'none',
  'border-top-color': [0, 0, 0, 1], 'border-right-color': [0, 0, 0, 1], 'border-bottom-color': [0, 0, 0, 1], 'border-left-color': [0, 0, 0, 1],
  width: 'auto',
  height: 'auto',
  color: [0, 0, 0, 1],
  'background-color': [0, 0, 0, 0],
  'font-family': 'Times',
  'font-size': 16,
  'font-weight': 400,
  'font-style': 'normal',
  'line-height': 'normal',
  'text-align': 'left',
};

const INHERITED = ['color', 'font-family', 'font-size', 'font-weight', 'font-style', 'line-height', 'text-align'];

/* ---------- Fontes ---------- */

/* As famílias que o curso tem, e as genéricas. Fora delas, o WebKit cai na Times. */
const FONT_FAMILIES = ['Helvetica', 'Georgia', 'Times', 'Verdana', 'Menlo'];
const GENERIC_FAMILIES: Record<string, string> = { serif: 'Times', 'sans-serif': 'Helvetica' };

type Font = { family: string; size: number; weight: 400 | 700 | 900; style: 'normal' | 'italic' };

function fontOf(style: Style): Font {
  return { family: style['font-family'], size: style['font-size'], weight: style['font-weight'], style: style['font-style'] };
}

function faceOf(font: Font): FontFace {
  const key = `${font.family}|${font.weight >= 600 ? 'bold' : 'normal'}|${font.style}`;
  const face = FONT_FACES[key];
  if (!face) throw new Error('no pocket font for ' + key);
  return face;
}

/* A largura de um texto: avanço de cada caractere, mais o kerning com o anterior, e as
   ligaduras fi e fl, como o CoreText. */
function measureText(text: string, font: Font): number {
  const face = faceOf(font);
  const chars = Array.from(text);
  let units = 0;
  let previous = '';
  for (let i = 0; i < chars.length; ) {
    // Uma ligadura (fi, fl) é um desenho só no lugar de duas letras. O kerning é entre desenhos:
    // a chave junta o texto do desenho anterior com o deste.
    let glyph = chars[i];
    if (i + 1 < chars.length && face.ligatures[glyph + chars[i + 1]] !== undefined) glyph += chars[i + 1];
    if (previous) units += face.kerning[previous + glyph] ?? 0;
    units += face.ligatures[glyph] ?? face.advances[glyph] ?? face.advances['?'];
    previous = glyph;
    i += Array.from(glyph).length;
  }
  return (units * font.size) / face.upem;
}

/* O WebKit guarda as medidas verticais de uma linha em float32, o número de 32 bits, e não no
   double de 64 bits do JavaScript. Num caso em vinte e poucos a diferença muda o último 1/64 de
   pixel da altura da linha; f32 arredonda um número para float32, e é usado nos mesmos lugares em
   que o WebKit o usa. */
const f32 = Math.fround;

/* As métricas verticais da fonte. Na Times e na Helvetica (e na Courier, que o curso não usa) o
   WebKit soma 15% da altura da fonte, arredondados, ao ascendente, por compatibilidade antiga. O
   ascendente e o descendente ficam fracionários; só lineSpacing, a altura de line-height: normal,
   é a soma das três métricas arredondadas. */
function fontMetrics(font: Font): { ascent: number; descent: number; lineGap: number; lineSpacing: number } {
  const face = faceOf(font);
  const size = f32(font.size);
  let ascent = f32(face.ascent * size / face.upem);
  const descent = f32(face.descent * size / face.upem);
  const lineGap = f32(face.lineGap * size / face.upem);
  if (font.family === 'Times' || font.family === 'Helvetica') ascent = f32(ascent + Math.floor((ascent + descent) * 0.15 + 0.5));
  return { ascent, descent, lineGap, lineSpacing: Math.round(ascent) + Math.round(descent) + Math.round(lineGap) };
}

/* ---------- Caixas, linhas e pintura ---------- */

type Edges = { top: number; right: number; bottom: number; left: number };

type Box = {
  kind: 'block' | 'anonymous' | 'inline' | 'text' | 'break';
  node: ElementNode | TextNode | null;
  style: Style;
  children: Box[];
  /* Só nas caixas de texto: o texto depois de juntar os espaços. */
  text?: string;
  /* A caixa da borda, depois do layout dos blocos. */
  x: number;
  y: number;
  width: number;
  height: number;
  margin: Edges;
  /* Num bloco cujo conteúdo é texto: as linhas. */
  lines: LineBox[];
};

/* Um pedaço de texto numa linha: uma palavra, com o espaço que vem depois dela quando há. */
type LineItem = { text: string; box: Box; x: number; width: number };
type Line = { items: LineItem[]; width: number };

type Fragment = { text: string; box: Box; x: number; width: number; baseline: number; font: Font; color: Color };
type InlineRect = { box: Box; x: number; y: number; width: number; height: number };
type LineBox = { x: number; y: number; width: number; height: number; baseline: number; fragments: Fragment[]; inlines: InlineRect[] };

type DisplayItem =
  | { type: 'rect'; x: number; y: number; width: number; height: number; color: Color }
  | { type: 'text'; x: number; y: number; text: string; font: Font; color: Color };

function newBox(kind: Box['kind'], node: Box['node'], style: Style): Box {
  return { kind, node, style, children: [], x: 0, y: 0, width: 0, height: 0, margin: { top: 0, right: 0, bottom: 0, left: 0 }, lines: [] };
}

function boxLabel(box: Box): string {
  if (box.kind === 'anonymous') return '(anonymous)';
  if (box.kind === 'text') return JSON.stringify(box.text ?? '');
  if (box.kind === 'break') return '<br>';
  return labelOf(box.node as ElementNode);
}

/* Um elemento como se escreve num seletor: `p#a.lead`. */
function labelOf(el: ElementNode): string {
  return el.tag + (el.attrs.id ? '#' + el.attrs.id : '') + (el.attrs.class ? '.' + el.attrs.class.trim().split(/\s+/).join('.') : '');
}

/* ---------- O caminho inteiro ---------- */

type Rendered = {
  tokens: Token[];
  document: DocumentNode;
  sheets: StyleSheet[];
  styles: Map<ElementNode, Style>;
  root: Box;
  display: DisplayItem[];
};

/* Da página à lista de pintura, com as peças de P: as do aluno onde ele já fez, a referência no
   resto. `width` é a largura da janela. */
function render(html: string, width: number, P: TestPieces): Rendered {
  const tokens = P.tokenize(html);
  const document = P.buildTree(tokens);
  const author = elementsOf(document)
    .filter(el => el.tag === 'style')
    .map(el => ({ origin: 'author' as Origin, rules: P.parseStylesheet(textContent(el)) }));
  const sheets: StyleSheet[] = [{ origin: 'agent', rules: P.parseStylesheet(AGENT_CSS) }, ...author];
  const styles = new Map<ElementNode, Style>();
  const walk = (node: DomNode | DocumentNode, parent: Style) => {
    if (node.kind === 'element') {
      const own = P.computeStyle(node, sheets, parent, P);
      styles.set(node, own);
      node.children.forEach(child => walk(child, own));
    } else if (node.kind === 'document') {
      node.children.forEach(child => walk(child, parent));
    }
  };
  walk(document, INITIAL_STYLE);
  const html_ = document.children.find(n => n.kind === 'element') as ElementNode;
  const root = P.buildBoxes(html_, el => styles.get(el)!);
  // A margem do html não colapsa com nada: a caixa dele começa abaixo dela.
  const top = root.style['margin-top'];
  P.layoutBlock(root, { x: 0, y: top === 'auto' ? 0 : top, width }, P);
  const display = P.paint(root);
  return { tokens, document, sheets, styles, root, display };
}

/* A cor da tela atrás da página: o fundo do html ou, quando ele não tem, o do body, que o CSS manda
   pintar a tela inteira e não a caixa (CSS Backgrounds 3, §2.11). Fica com quem desenha a lista, e
   não na peça paint: o retângulo que ela dá ao body cai por cima, da mesma cor. */
function canvasColor(root: Box): Color {
  const body = root.children.find(c => c.node?.kind === 'element' && c.node.tag === 'body');
  const colors = [root, body].map(box => box?.style['background-color']);
  return colors.find(c => c && c[3] > 0) ?? [255, 255, 255, 1];
}

/* As caixas de bloco com posição, para comparar com o getBoundingClientRect do WebKit. */
function blockRects(root: Box): { label: string; x: number; y: number; width: number; height: number }[] {
  const out: { label: string; x: number; y: number; width: number; height: number }[] = [];
  const walk = (box: Box) => {
    if (box.kind === 'block') out.push({ label: boxLabel(box), x: box.x, y: box.y, width: box.width, height: box.height });
    box.children.forEach(walk);
  };
  walk(root);
  return out;
}

/* As linhas de cada bloco: o texto de cada uma e onde começa cada palavra. */
function lineTexts(root: Box): string[][] {
  const out: string[][] = [];
  const walk = (box: Box) => {
    if (box.lines.length) out.push(box.lines.map(l => l.fragments.map(f => f.text).join('')));
    box.children.forEach(walk);
  };
  walk(root);
  return out;
}
