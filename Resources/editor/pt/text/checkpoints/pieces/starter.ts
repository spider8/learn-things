type Piece = { source: 'original' | 'added'; start: number; length: number };

class PieceTable {
  // O arquivo como foi aberto. Nada nunca o muda.
  original: string;
  // Tudo o que foi digitado depois, na ordem em que foi digitado. Só cresce.
  added = '';
  // O texto é estes pedaços, um depois do outro.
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
