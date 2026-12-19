// en: One change: the text before and after it, and where the cursor was when it began.
// pt: Uma mudança: o texto antes e depois dela, e onde o cursor estava quando ela começou.
type Edit = { before: string; after: string; cursor: Pos };

class History {
  // en: The changes that u can undo, the last one at the end.
  // pt: As mudanças que o u pode desfazer, a última no fim.
  done: Edit[] = [];
  // en: The changes that <C-r> can redo.
  // pt: As mudanças que o <C-r> pode refazer.
  undone: Edit[] = [];

  push(edit: Edit): void {}

  undo(): Edit | null {
    return null;
  }

  redo(): Edit | null {
    return null;
  }
}
