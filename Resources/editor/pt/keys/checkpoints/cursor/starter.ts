// Aonde um movimento leva o cursor, ou null quando ele não pode andar.
function cursorMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  switch (m.key) {
    case 'l':
      return { to: { row: pos.row, col: pos.col + 1 }, kind: 'exclusive', want: pos.col + 1, ok: true };
  }
  return null;
}
