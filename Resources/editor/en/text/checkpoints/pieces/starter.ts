type Piece = { source: 'original' | 'added'; start: number; length: number };

class PieceTable {
  // The file as it was opened. Nothing ever changes it.
  original: string;
  // Everything typed since, in the order it was typed. It only grows.
  added = '';
  // The text is these pieces, one after the other.
  pieces: Piece[] = [];

  constructor(text: string) {
    this.original = text;
  }

  get length(): number {
    return 0;
  }

  insert(at: number, text: string): void {}

  delete(from: number, to: number): void {}

  slice(from: number, to: number): string {
    return '';
  }
}
