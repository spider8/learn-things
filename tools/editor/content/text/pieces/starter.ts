type Piece = { source: 'original' | 'added'; start: number; length: number };

class PieceTable {
  // en: The file as it was opened. Nothing ever changes it.
  // pt: O arquivo como foi aberto. Nada nunca o muda.
  original: string;
  // en: Everything typed since, in the order it was typed. It only grows.
  // pt: Tudo o que foi digitado depois, na ordem em que foi digitado. Só cresce.
  added = '';
  // en: The text is these pieces, one after the other.
  // pt: O texto é estes pedaços, um depois do outro.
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
