// Where Insert mode starts for i, a, I, A, o and O. o and O also open a line.
function startInsert(doc: Doc, cursor: Pos, key: string): Pos {
  return cursor;
}

// One key typed in Insert mode: a character, <CR>, <BS> or <Tab>.
function insertKey(doc: Doc, cursor: Pos, key: string): Pos {
  return cursor;
}

// Where the cursor goes when <Esc> leaves Insert mode.
function leaveInsert(doc: Doc, cursor: Pos): Pos {
  return cursor;
}
