// Mantém buffers vazios com a placa e entrega o que vem neles.
//
// Já definidos, prontos para usar:
//   const CARD_HEADER = 12
//   const MIN_RECEIVED = 26
//   class DescriptorRing { free(): number; post(buffer: number[]): boolean; reclaim(): { buffer, length } | null }

class FrameReceiver {
  constructor(
    private readonly ring: DescriptorRing,
    private readonly bufferSize: number,
    // Há buffers vazios novos.
    private readonly notify: () => void,
    // Um quadro bom, sem o cabeçalho da placa.
    private readonly deliver: (frame: number[]) => void,
  ) {}

  // Enche o anel de buffers vazios.
  fill(): void {
    // TODO
  }

  // Recolhe no máximo limit buffers e devolve quantos recolheu.
  receive(limit: number): number {
    return -1; // TODO
  }

  stats(): { frames: number; bytes: number; errors: number } {
    return { frames: -1, bytes: -1, errors: -1 }; // TODO
  }
}
