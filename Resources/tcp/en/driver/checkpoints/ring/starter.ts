// The driver's side of a ring of slots shared with the card.
//
// Already defined, ready to use:
//   interface Slot { buffer: number[] | null; length: number; owner: 'driver' | 'card' }
//   interface Completion { buffer: number[]; length: number }

class DescriptorRing {
  constructor(private readonly slots: Slot[]) {}

  // How many more buffers fit.
  free(): number {
    return -1; // TODO
  }

  // Hands a buffer to the card. false if there is no free slot.
  post(buffer: number[]): boolean {
    return false; // TODO
  }

  // Takes back the oldest buffer, if the card has returned it.
  reclaim(): Completion | null {
    return null; // TODO
  }
}
