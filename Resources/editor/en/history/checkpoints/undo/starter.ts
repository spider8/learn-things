// One change: the text before and after it, and where the cursor was when it began.
type Edit = { before: string; after: string; cursor: Pos };

class History {
  // The changes that u can undo, the last one at the end.
  done: Edit[] = [];
  // The changes that <C-r> can redo.
  undone: Edit[] = [];

  push(edit: Edit): void {}

  undo(): Edit | null {
    return null;
  }

  redo(): Edit | null {
    return null;
  }
}
