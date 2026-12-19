// Separe o arquivo em texto e quebra final, e junte os dois de volta.
function openText(content: string): { text: string; finalNewline: boolean } {
  return { text: content, finalNewline: false };
}

function saveText(text: string, finalNewline: boolean): string {
  return text;
}

class LineBuffer {
  // Uma string por linha, sem as quebras.
  lines: string[] = [''];

  constructor(text: string) {}

  get length(): number {
    return 0;
  }

  slice(from: number, to: number): string {
    return '';
  }

  insert(at: number, text: string): void {}

  delete(from: number, to: number): void {}
}
