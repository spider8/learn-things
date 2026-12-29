// A janela de congestionamento do Reno, contada em segmentos.

class CongestionControl {
  constructor(initialWindow: number) {
    // TODO
  }

  // Um ack que confirma dados novos.
  onAck(): void {
    // TODO
  }

  // Um ack repetido, com inFlight segmentos em voo.
  onDuplicateAck(inFlight: number): void {
    // TODO
  }

  // O temporizador venceu, com inFlight segmentos em voo.
  onTimeout(inFlight: number): void {
    // TODO
  }

  // A cwnd: quantos segmentos podem estar em voo.
  window(): number {
    return 0; // TODO
  }

  // O ssthresh: onde a partida lenta acaba.
  threshold(): number {
    return 0; // TODO
  }
}
