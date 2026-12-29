/* As peças da parte "Além do CS 144". Nenhuma tem outra peça por baixo: cada uma é uma conta que o
   TCP de verdade faz e a pilha do curso dispensa. Roda depois de http.ts. */

/* ---------- Checkpoint 1 ---------- */

// en: The 16-bit sum with every carry added back, before the bits are flipped.
// pt: A soma de 16 bits com todo vai-um somado de volta, antes de virar os bits.
function onesComplementSum(bytes: number[]): number {
  let sum = 0;
  // en: An odd length is completed with a zero byte at the end.
  // pt: Um tamanho ímpar se completa com um byte zero no fim.
  for (let i = 0; i < bytes.length; i += 2) sum += bytes[i] * 256 + (bytes[i + 1] ?? 0);
  while (sum > 0xffff) sum = (sum & 0xffff) + (sum >>> 16);
  return sum;
}

function internetChecksum(bytes: number[]): number {
  return 0xffff - onesComplementSum(bytes);
}

function checksumHolds(bytes: number[]): boolean {
  return onesComplementSum(bytes) === 0xffff;
}

function tcpChecksum(src: string, dst: string, segment: number[]): number {
  const address = (ip: string) => ip.split('.').map(Number);
  const length = [segment.length >>> 8, segment.length & 0xff];
  return internetChecksum([...address(src), ...address(dst), 0, 6, ...length, ...segment]);
}

/* ---------- Checkpoint 2 ---------- */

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

/* ---------- Checkpoint 3 ---------- */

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
