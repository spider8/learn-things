// The name of the key a KeyboardEvent describes, or null when the editor should ignore it.
function keyName(e: { key: string; ctrlKey: boolean; altKey: boolean; metaKey: boolean }): string | null {
  return null;
}

// 'd2w<Esc>' becomes ['d', '2', 'w', '<Esc>'].
function parseKeys(notation: string): string[] {
  return notation.split('');
}
