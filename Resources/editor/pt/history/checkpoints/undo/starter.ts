// Uma mudança: o texto antes e depois dela, e onde o cursor estava quando ela começou.
type Edit = { before: string; after: string; cursor: Pos };

class History {
  // As mudanças que o u pode desfazer, a última no fim.
  done: Edit[] = [];
  // As mudanças que o <C-r> pode refazer.
  undone: Edit[] = [];

  push(edit: Edit): void {}

  undo(): Edit | null {
    return null;
  }

  redo(): Edit | null {
    return null;
  }
}
