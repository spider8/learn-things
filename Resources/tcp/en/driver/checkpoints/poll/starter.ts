// Trades one interrupt per frame for turns with a limit.
//
// Already defined, ready to use:
//   interface InterruptLine { disable(): void; enable(): void; hasWork(): boolean }

class ReceivePoller {
  constructor(
    private readonly line: InterruptLine,
    // Asks for a turn: the system will call poll later.
    private readonly schedule: () => void,
    // Takes at most limit frames and returns how many it took.
    private readonly receive: (limit: number) => number,
  ) {}

  // The card rang the bell.
  onInterrupt(): void {
    // TODO
  }

  // One turn. Returns how many frames it took.
  poll(budget: number): number {
    return -1; // TODO
  }
}
