// Pronto: margens como a maior positiva e a mais negativa, e pequenos leitores de uma caixa.
type Margins = { positive: number; negative: number };

// Margens que se tocam colapsam numa só: a maior positiva mais a mais negativa.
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

// Se um bloco de texto tem algo para pôr numa linha: um texto ou um <br>. Elementos vazios, como
// em <p><b></b></p>, não fazem linha nenhuma.
function hasLines(box: Box): boolean {
  return box.children.some(c => c.kind === 'text' || c.kind === 'break' || hasLines(c));
}

// Faz o layout de um bloco cuja borda de cima vai em at.y, dentro de um bloco contêiner que começa
// em at.x e tem at.width de largura: preenche box.x, y, width, height e margin. Um bloco de texto
// passa as linhas para P.layoutInline(box, x, y, width, P), que devolve a altura delas.
function layoutBlock(box: Box, at: { x: number; y: number; width: number }, P: TestPieces): void {
}
