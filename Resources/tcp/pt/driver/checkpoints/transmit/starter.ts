// Entrega quadros à placa e para a fila quando o anel enche.
//
// Já definidos, prontos para usar:
//   const CARD_HEADER = 12
//   class DescriptorRing { free(): number; post(buffer: number[]): boolean; reclaim(): { buffer, length } | null }

class FrameTransmitter {
  constructor(
    private readonly ring: DescriptorRing,
    // Toca a campainha da placa.
    private readonly notify: () => void,
    // Há lugar de novo.
    private readonly wake: () => void,
  ) {}

  // false se não há vaga.
  send(frame: number[]): boolean {
    return false; // TODO
  }

  isStopped(): boolean {
    return false; // TODO
  }

  // A placa terminou com um ou mais buffers.
  onInterrupt(): void {
    // TODO
  }

  stats(): { frames: number; bytes: number } {
    return { frames: -1, bytes: -1 }; // TODO
  }
}
