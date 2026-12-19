// Split the file into text and final newline, and put them back together.
function openText(content: string): { text: string; finalNewline: boolean } {
  return { text: content, finalNewline: false };
}

function saveText(text: string, finalNewline: boolean): string {
  return text;
}

class LineBuffer {
  // One string per line, without the newlines.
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
