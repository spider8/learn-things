class GapBuffer {
  // O texto e o buraco num array só; o buraco vai de chars[gapStart] até chars[gapEnd - 1].
  chars: string[] = [];
  gapStart = 0;
  gapEnd = 0;

  constructor(text: string, capacity = 16) {}

  get length(): number {
    return 0;
  }

  moveGap(at: number): void {}

  insert(at: number, text: string): void {}

  delete(from: number, to: number): void {}

  slice(from: number, to: number): string {
    return '';
  }
}
