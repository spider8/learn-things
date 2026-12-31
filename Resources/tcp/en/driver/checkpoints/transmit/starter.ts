// Hands frames to the card and stops the queue when the ring fills up.
//
// Already defined, ready to use:
//   const CARD_HEADER = 12
//   class DescriptorRing { free(): number; post(buffer: number[]): boolean; reclaim(): { buffer, length } | null }

class FrameTransmitter {
  constructor(
    private readonly ring: DescriptorRing,
    // Rings the card's doorbell.
    private readonly notify: () => void,
    // There is room again.
    private readonly wake: () => void,
  ) {}

  // false if there is no slot.
  send(frame: number[]): boolean {
    return false; // TODO
  }

  isStopped(): boolean {
    return false; // TODO
  }

  // The card has finished with one or more buffers.
  onInterrupt(): void {
    // TODO
  }

  stats(): { frames: number; bytes: number } {
    return { frames: -1, bytes: -1 }; // TODO
  }
}
