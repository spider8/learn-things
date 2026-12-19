// en: Where Insert mode starts for i, a, I, A, o and O. o and O also open a line.
// pt: Onde o modo Inserção começa para i, a, I, A, o e O. o e O também abrem uma linha.
function startInsert(doc: Doc, cursor: Pos, key: string): Pos {
  return cursor;
}

// en: One key typed in Insert mode: a character, <CR>, <BS> or <Tab>.
// pt: Uma tecla digitada no modo Inserção: um caractere, <CR>, <BS> ou <Tab>.
function insertKey(doc: Doc, cursor: Pos, key: string): Pos {
  return cursor;
}

// en: Where the cursor goes when <Esc> leaves Insert mode.
// pt: Para onde o cursor vai quando o <Esc> sai do modo Inserção.
function leaveInsert(doc: Doc, cursor: Pos): Pos {
  return cursor;
}
