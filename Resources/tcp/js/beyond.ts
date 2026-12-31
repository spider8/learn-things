/* The pieces of the "Beyond CS 144" part. None has another piece underneath: each is a computation
   that real TCP does and the course's stack leaves out. Runs after driver.ts. */

/* ---------- Checkpoint 1 ---------- */

class RTTEstimator {
  private smoothed: number | null = null;
  private variation = 0;
  private current: number;

  constructor(initialRTO: number, private readonly minRTO: number, private readonly maxRTO: number) {
    this.current = initialRTO;
  }

  sample(rtt: number, retransmitted: boolean): void {
    // en: Karn: this ack could answer either copy, so the measurement means nothing.
    // pt: Karn: este ack pode responder a qualquer das cópias, então a medida não vale.
    if (retransmitted) return;
    if (this.smoothed === null) {
      this.smoothed = rtt;
      this.variation = rtt / 2;
    } else {
      // en: The variation comes first: it compares the sample with the old average.
      // pt: A variação vem antes: ela compara a amostra com a média antiga.
      this.variation = (3 / 4) * this.variation + (1 / 4) * Math.abs(this.smoothed - rtt);
      this.smoothed = (7 / 8) * this.smoothed + (1 / 8) * rtt;
    }
    this.current = this.clamp(this.smoothed + 4 * this.variation);
  }

  timeout(): void {
    this.current = Math.min(this.current * 2, this.maxRTO);
  }

  srtt(): number | null { return this.smoothed; }
  rttvar(): number { return this.variation; }
  rto(): number { return this.current; }

  private clamp(ms: number): number {
    return Math.min(Math.max(ms, this.minRTO), this.maxRTO);
  }
}

/* ---------- Checkpoint 2 ---------- */

class CongestionControl {
  private cwnd: number;
  private ssthresh = Infinity;
  private duplicates = 0;
  // en: Acks counted toward the next segment, in congestion avoidance.
  // pt: Acks contados para o próximo segmento, na prevenção de congestionamento.
  private credit = 0;

  constructor(initialWindow: number) {
    this.cwnd = initialWindow;
  }

  onAck(): void {
    this.duplicates = 0;
    if (this.cwnd < this.ssthresh) {
      this.cwnd++;
      return;
    }
    this.credit++;
    if (this.credit < this.cwnd) return;
    this.credit = 0;
    this.cwnd++;
  }

  onDuplicateAck(inFlight: number): void {
    this.duplicates++;
    // en: Only the third one: the fourth reports the same loss.
    // pt: Só o terceiro: o quarto fala da mesma perda.
    if (this.duplicates !== 3) return;
    this.cwnd = this.cut(inFlight);
  }

  onTimeout(inFlight: number): void {
    this.cut(inFlight);
    this.cwnd = 1;
    this.duplicates = 0;
  }

  window(): number { return this.cwnd; }
  threshold(): number { return this.ssthresh; }

  private cut(inFlight: number): number {
    this.ssthresh = Math.max(Math.floor(inFlight / 2), 2);
    this.credit = 0;
    return this.ssthresh;
  }
}
