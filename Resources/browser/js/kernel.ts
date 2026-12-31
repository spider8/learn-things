/* The pocket browser's kernel: what connects the pieces and is not a learner piece. The types the
   pieces exchange, text measurement with the pocket fonts, the user agent style sheet, a page's
   whole path to the display list, and the snapshots the tests and the lab show. Runs after fonts.ts
   and before pieces.ts. */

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

/* The tree in the format of the html5lib tests, which is also how the lab shows it: one line per
   node, two spaces per level, attributes in alphabetical order. */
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

/* A compound selector (p.nota#a) and the combinator that links it to the compound on its left. */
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

/* The text of a token list, as it was, without the surrounding whitespace. */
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

/* A color in tokens: name, #rgb, #rrggbb, transparent or currentcolor (which becomes null: the
   caller decides whose text color it is). undefined when it is not a color. */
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

/* WebKit stores lengths in multiples of 1/64 px (LayoutUnit), rounding down. */
function layoutUnit(px: number): number {
  return Math.floor(px * 64 + 1e-7) / 64;
}

/* The user agent style sheet: the part of WebKit's (html.css) that the course covers. */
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

/* The style the root element inherits: WebKit's default, 16 px Times. */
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

/* ---------- Fonts ---------- */

/* The families the course has, and the generic ones. Outside them, WebKit falls back to Times. */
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

/* The width of a text: each character's advance, plus the kerning with the previous one, and the fi
   and fl ligatures, like CoreText. */
function measureText(text: string, font: Font): number {
  const face = faceOf(font);
  const chars = Array.from(text);
  let units = 0;
  let previous = '';
  for (let i = 0; i < chars.length; ) {
    // A ligature (fi, fl) is a single glyph in place of two letters. Kerning is between glyphs: the
    // key joins the previous glyph's text with this one's.
    let glyph = chars[i];
    if (i + 1 < chars.length && face.ligatures[glyph + chars[i + 1]] !== undefined) glyph += chars[i + 1];
    if (previous) units += face.kerning[previous + glyph] ?? 0;
    units += face.ligatures[glyph] ?? face.advances[glyph] ?? face.advances['?'];
    previous = glyph;
    i += Array.from(glyph).length;
  }
  return (units * font.size) / face.upem;
}

/* WebKit stores a line's vertical measures in float32, the 32-bit number, not in JavaScript's
   64-bit double. In one case out of twenty-odd the difference changes the last 1/64 pixel of the
   line height; f32 rounds a number to float32, and is used in the same places where WebKit uses it. */
const f32 = Math.fround;

/* The font's vertical metrics. In Times and Helvetica (and in Courier, which the course does not
   use) WebKit adds 15% of the font height, rounded, to the ascent, for old compatibility. Ascent
   and descent stay fractional; only lineSpacing, the height of line-height: normal, is the sum of
   the three rounded metrics. */
function fontMetrics(font: Font): { ascent: number; descent: number; lineGap: number; lineSpacing: number } {
  const face = faceOf(font);
  const size = f32(font.size);
  let ascent = f32(face.ascent * size / face.upem);
  const descent = f32(face.descent * size / face.upem);
  const lineGap = f32(face.lineGap * size / face.upem);
  if (font.family === 'Times' || font.family === 'Helvetica') ascent = f32(ascent + Math.floor((ascent + descent) * 0.15 + 0.5));
  return { ascent, descent, lineGap, lineSpacing: Math.round(ascent) + Math.round(descent) + Math.round(lineGap) };
}

/* ---------- Boxes, lines and painting ---------- */

type Edges = { top: number; right: number; bottom: number; left: number };

type Box = {
  kind: 'block' | 'anonymous' | 'inline' | 'text' | 'break';
  node: ElementNode | TextNode | null;
  style: Style;
  children: Box[];
  /* Only in text boxes: the text after collapsing the spaces. */
  text?: string;
  /* The border box, after block layout. */
  x: number;
  y: number;
  width: number;
  height: number;
  margin: Edges;
  /* In a block whose content is text: the lines. */
  lines: LineBox[];
};

/* A piece of text on a line: a word, with the space that follows it when there is one. */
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

/* An element as written in a selector: `p#a.lead`. */
function labelOf(el: ElementNode): string {
  return el.tag + (el.attrs.id ? '#' + el.attrs.id : '') + (el.attrs.class ? '.' + el.attrs.class.trim().split(/\s+/).join('.') : '');
}

/* ---------- The whole path ---------- */

type Rendered = {
  tokens: Token[];
  document: DocumentNode;
  sheets: StyleSheet[];
  styles: Map<ElementNode, Style>;
  root: Box;
  display: DisplayItem[];
};

/* From the page to the display list, with the pieces from P: the learner's where they exist, the
   reference for the rest. `width` is the window width. */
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
  // The html margin collapses with nothing: its box starts below it.
  const top = root.style['margin-top'];
  P.layoutBlock(root, { x: 0, y: top === 'auto' ? 0 : top, width }, P);
  const display = P.paint(root);
  return { tokens, document, sheets, styles, root, display };
}

/* The canvas color behind the page: the html background or, when it has none, the body's, which CSS
   says paints the whole canvas and not the box (CSS Backgrounds 3, §2.11). It belongs to whoever
   draws the list, not to the paint piece: the rectangle it gives the body falls on top, in the same
   color. */
function canvasColor(root: Box): Color {
  const body = root.children.find(c => c.node?.kind === 'element' && c.node.tag === 'body');
  const colors = [root, body].map(box => box?.style['background-color']);
  return colors.find(c => c && c[3] > 0) ?? [255, 255, 255, 1];
}

/* The block boxes with position, to compare with WebKit's getBoundingClientRect. */
function blockRects(root: Box): { label: string; x: number; y: number; width: number; height: number }[] {
  const out: { label: string; x: number; y: number; width: number; height: number }[] = [];
  const walk = (box: Box) => {
    if (box.kind === 'block') out.push({ label: boxLabel(box), x: box.x, y: box.y, width: box.width, height: box.height });
    box.children.forEach(walk);
  };
  walk(root);
  return out;
}

/* The lines of each block: the text of each one and where each word starts. */
function lineTexts(root: Box): string[][] {
  const out: string[][] = [];
  const walk = (box: Box) => {
    if (box.lines.length) out.push(box.lines.map(l => l.fragments.map(f => f.text).join('')));
    box.children.forEach(walk);
  };
  walk(root);
  return out;
}
