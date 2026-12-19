// d, c or y over a range: changes the text (except y) and returns the cursor and what goes to the register.
function applyOperator(doc: Doc, op: string, range: Range): { cursor: Pos; register: Register | null } {
  return { cursor: { row: 0, col: 0 }, register: null };
}

// p (after) or P (above, before): puts the register count times and returns the cursor.
function put(doc: Doc, cursor: Pos, register: Register, above: boolean, count: number): Pos {
  return cursor;
}
