// Given: margins as the largest positive and the most negative, and small readers of a box.
type Margins = { positive: number; negative: number };

// Margins that touch collapse into one: the largest positive one plus the most negative one.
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

// Whether a block of text has something to put on a line: a text or a <br>. Empty elements, as
// in <p><b></b></p>, make none.
function hasLines(box: Box): boolean {
  return box.children.some(c => c.kind === 'text' || c.kind === 'break' || hasLines(c));
}

// Lays out a block whose top border edge goes at at.y, inside a containing block that starts at
// at.x and is at.width wide: sets box.x, y, width, height and margin. A block of text hands its
// lines to P.layoutInline(box, x, y, width, P), which returns their height.
function layoutBlock(box: Box, at: { x: number; y: number; width: number }, P: TestPieces): void {
}
