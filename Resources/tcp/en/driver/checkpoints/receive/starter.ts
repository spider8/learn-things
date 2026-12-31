// Keeps empty buffers with the card and delivers what comes in them.
//
// Already defined, ready to use:
//   const CARD_HEADER = 12
//   const MIN_RECEIVED = 26
//   class DescriptorRing { free(): number; post(buffer: number[]): boolean; reclaim(): { buffer, length } | null }

class FrameReceiver {
  constructor(
    private readonly ring: DescriptorRing,
    private readonly bufferSize: number,
    // There are new empty buffers.
    private readonly notify: () => void,
    // A good frame, without the card's header.
    private readonly deliver: (frame: number[]) => void,
  ) {}

  // Fills the ring with empty buffers.
  fill(): void {
    // TODO
  }

  // Takes at most limit buffers and returns how many it took.
  receive(limit: number): number {
    return -1; // TODO
  }

  stats(): { frames: number; bytes: number; errors: number } {
    return { frames: -1, bytes: -1, errors: -1 }; // TODO
  }
}
