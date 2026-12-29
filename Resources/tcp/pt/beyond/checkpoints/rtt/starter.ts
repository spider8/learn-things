// O RTO medido, da RFC 6298. Todos os tempos em milissegundos, sem arredondar.

class RTTEstimator {
  constructor(private readonly initialRTO: number, private readonly minRTO: number, private readonly maxRTO: number) {}

  // Uma ida e volta medida. Se o segmento foi retransmitido, a medida não vale.
  sample(rtt: number, retransmitted: boolean): void {
    // TODO
  }

  // O temporizador venceu.
  timeout(): void {
    // TODO
  }

  // A média suavizada, ou null antes da primeira medida.
  srtt(): number | null {
    return null; // TODO
  }

  // Quanto as medidas costumam variar.
  rttvar(): number {
    return 0; // TODO
  }

  // Quanto esperar por um ack agora.
  rto(): number {
    return 0; // TODO
  }
}
