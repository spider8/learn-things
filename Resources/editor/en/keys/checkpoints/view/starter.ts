type View = { top: number; left: number; width: number; height: number };
type Screen = { view: View; rows: string[]; cursor: Pos };

const TAB_WIDTH = 4;

// The screen column of a column of the line, with tabs expanded.
function screenColumn(line: string, col: number): number {
  return col;
}

// The window after the cursor moved: scrolled so it fits, the visible rows and where the cursor is on them.
function layoutScreen(doc: Doc, view: View, cursor: Pos): Screen {
  return { view, rows: [], cursor };
}
