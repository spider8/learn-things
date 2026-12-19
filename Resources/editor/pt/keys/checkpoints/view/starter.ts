type View = { top: number; left: number; width: number; height: number };
type Screen = { view: View; rows: string[]; cursor: Pos };

const TAB_WIDTH = 4;

// A coluna da tela de uma coluna da linha, com as tabulações expandidas.
function screenColumn(line: string, col: number): number {
  return col;
}

// A janela depois que o cursor andou: rolada para ele caber, as linhas visíveis e onde o cursor está nelas.
function layoutScreen(doc: Doc, view: View, cursor: Pos): Screen {
  return { view, rows: [], cursor };
}
