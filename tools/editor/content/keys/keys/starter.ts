// en: The name of the key a KeyboardEvent describes, or null when the editor should ignore it.
// pt: O nome da tecla que um KeyboardEvent descreve, ou null quando o editor deve ignorá-la.
function keyName(e: { key: string; ctrlKey: boolean; altKey: boolean; metaKey: boolean }): string | null {
  return null;
}

// en: 'd2w<Esc>' becomes ['d', '2', 'w', '<Esc>'].
// pt: 'd2w<Esc>' vira ['d', '2', 'w', '<Esc>'].
function parseKeys(notation: string): string[] {
  return notation.split('');
}
