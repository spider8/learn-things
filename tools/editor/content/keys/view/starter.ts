type View = { top: number; left: number; width: number; height: number };
type Screen = { view: View; rows: string[]; cursor: Pos };

const TAB_WIDTH = 4;

// en: The screen column of a column of the line, with tabs expanded.
// pt: A coluna da tela de uma coluna da linha, com as tabulações expandidas.
function screenColumn(line: string, col: number): number {
  return col;
}

// en: The window after the cursor moved: scrolled so it fits, the visible rows and where the cursor is on them.
// pt: A janela depois que o cursor andou: rolada para ele caber, as linhas visíveis e onde o cursor está nelas.
function layoutScreen(doc: Doc, view: View, cursor: Pos): Screen {
  return { view, rows: [], cursor };
}
