// The few named references the course knows. The ones marked legacy also work without the
// semicolon, as they did before HTML5.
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

// Inside these elements the text is raw: no tags until the matching end tag. In title and
// textarea the references still work.
const RAW_TEXT = new Set(['style', 'script']);
const ESCAPABLE_RAW_TEXT = new Set(['title', 'textarea']);

// The characters of a page cut into tokens: the doctype, start and end tags with their
// attributes, text and comments. Token and Attr are in the kernel.
function tokenize(html: string): Token[] {
  return [];
}
