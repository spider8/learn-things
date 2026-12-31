// O lado do driver de um anel de vagas dividido com a placa.
//
// Já definidos, prontos para usar:
//   interface Slot { buffer: number[] | null; length: number; owner: 'driver' | 'card' }
//   interface Completion { buffer: number[]; length: number }

class DescriptorRing {
  constructor(private readonly slots: Slot[]) {}

  // Quantos buffers ainda cabem.
  free(): number {
    return -1; // TODO
  }

  // Entrega um buffer à placa. false se não há vaga livre.
  post(buffer: number[]): boolean {
    return false; // TODO
  }

  // Recolhe o buffer mais antigo, se a placa já o devolveu.
  reclaim(): Completion | null {
    return null; // TODO
  }
}
