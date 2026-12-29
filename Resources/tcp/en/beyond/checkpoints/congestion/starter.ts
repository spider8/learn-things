// Reno's congestion window, counted in segments.

class CongestionControl {
  constructor(initialWindow: number) {
    // TODO
  }

  // An ack that acknowledges new data.
  onAck(): void {
    // TODO
  }

  // A duplicate ack, with inFlight segments in flight.
  onDuplicateAck(inFlight: number): void {
    // TODO
  }

  // The timer expired, with inFlight segments in flight.
  onTimeout(inFlight: number): void {
    // TODO
  }

  // cwnd: how many segments may be in flight.
  window(): number {
    return 0; // TODO
  }

  // ssthresh: where slow start ends.
  threshold(): number {
    return 0; // TODO
  }
}
