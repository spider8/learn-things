// As poucas referências por nome que o curso conhece. As marcadas como antigas funcionam
// também sem o ponto e vírgula, como antes do HTML5.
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

// Dentro destes elementos o texto é bruto: nenhuma tag até a de fim correspondente. Em title
// e textarea as referências continuam valendo.
const RAW_TEXT = new Set(['style', 'script']);
const ESCAPABLE_RAW_TEXT = new Set(['title', 'textarea']);

// Os caracteres de uma página cortados em tokens: o doctype, as tags de início e de fim com os
// atributos, o texto e os comentários. Token e Attr estão no núcleo.
function tokenize(html: string): Token[] {
  return [];
}
