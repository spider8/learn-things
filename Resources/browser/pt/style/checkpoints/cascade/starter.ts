// Pronto: as tabelas das propriedades. expandShorthand transforma margin, padding, border e font
// nas propriedades longas, e valid diz se uma propriedade aceita um valor.
const SIDES = ['top', 'right', 'bottom', 'left'] as const;

// Atalhos viram as propriedades longas. margin: 1px 2px é cima e baixo 1px, lados 2px.
function expandShorthand(name: string, value: CssToken[]): [string, CssToken[]][] {
  const words = value.filter(t => t.type !== 'whitespace');
  // inherit e initial vêm sozinhos e chegam a todas as propriedades longas; junto de outras
  // palavras, ou com uma palavra que a propriedade longa não aceita, o atalho inteiro é inválido.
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
    // border: largura estilo cor, em qualquer ordem, cada um opcional; o que falta volta ao
    // valor inicial (medium é 3px, none, currentcolor).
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
    // font: [estilo] [peso] tamanho[/altura da linha] família. O que falta volta a normal.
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

// O valor de cada propriedade que vence a cascata no elemento. As folhas vêm em ordem: a
// do navegador, depois as do autor; o atributo style é uma origem própria. P tem as peças em uso:
// chame P.parseSelectors, P.matches e P.parseStylesheet, e as suas é que rodam.
function cascade(el: ElementNode, sheets: StyleSheet[], P: TestPieces): Record<string, CssToken[]> {
  return {};
}

// O estilo computado: os valores declarados transformados em pixels, cores e palavras-chave, e as
// propriedades herdadas tiradas do pai. INITIAL_STYLE e INHERITED estão no núcleo.
function computeStyle(el: ElementNode, sheets: StyleSheet[], parent: Style, P: TestPieces): Style {
  return { ...INITIAL_STYLE };
}
