// O nome da tecla que um KeyboardEvent descreve, ou null quando o editor deve ignorá-la.
function keyName(e: { key: string; ctrlKey: boolean; altKey: boolean; metaKey: boolean }): string | null {
  return null;
}

// 'd2w<Esc>' vira ['d', '2', 'w', '<Esc>'].
function parseKeys(notation: string): string[] {
  return notation.split('');
}
