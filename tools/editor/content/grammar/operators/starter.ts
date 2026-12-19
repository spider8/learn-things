// en: d, c or y over a range: changes the text (except y) and returns the cursor and what goes to the register.
// pt: d, c ou y sobre um trecho: muda o texto (menos o y) e devolve o cursor e o que vai para o registrador.
function applyOperator(doc: Doc, op: string, range: Range): { cursor: Pos; register: Register | null } {
  return { cursor: { row: 0, col: 0 }, register: null };
}

// en: p (after) or P (above, before): puts the register count times and returns the cursor.
// pt: p (depois) ou P (em cima, antes): cola o registrador count vezes e devolve o cursor.
function put(doc: Doc, cursor: Pos, register: Register, above: boolean, count: number): Pos {
  return cursor;
}
