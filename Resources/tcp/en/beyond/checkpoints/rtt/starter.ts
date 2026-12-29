// The measured RTO, from RFC 6298. All times in milliseconds, unrounded.

class RTTEstimator {
  constructor(private readonly initialRTO: number, private readonly minRTO: number, private readonly maxRTO: number) {}

  // One measured round trip. If the segment was retransmitted, the measurement does not count.
  sample(rtt: number, retransmitted: boolean): void {
    // TODO
  }

  // The timer expired.
  timeout(): void {
    // TODO
  }

  // The smoothed average, or null before the first measurement.
  srtt(): number | null {
    return null; // TODO
  }

  // How much the measurements tend to vary.
  rttvar(): number {
    return 0; // TODO
  }

  // How long to wait for an ack right now.
  rto(): number {
    return 0; // TODO
  }
}
