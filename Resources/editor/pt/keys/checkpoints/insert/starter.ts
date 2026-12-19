// Onde o modo Inserção começa para i, a, I, A, o e O. o e O também abrem uma linha.
function startInsert(doc: Doc, cursor: Pos, key: string): Pos {
  return cursor;
}

// Uma tecla digitada no modo Inserção: um caractere, <CR>, <BS> ou <Tab>.
function insertKey(doc: Doc, cursor: Pos, key: string): Pos {
  return cursor;
}

// Para onde o cursor vai quando o <Esc> sai do modo Inserção.
function leaveInsert(doc: Doc, cursor: Pos): Pos {
  return cursor;
}
