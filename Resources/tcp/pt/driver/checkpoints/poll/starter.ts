// Troca uma interrupção por quadro por turnos com limite.
//
// Já definido, pronto para usar:
//   interface InterruptLine { disable(): void; enable(): void; hasWork(): boolean }

class ReceivePoller {
  constructor(
    private readonly line: InterruptLine,
    // Pede um turno: o sistema chama poll mais tarde.
    private readonly schedule: () => void,
    // Recolhe no máximo limit quadros e devolve quantos recolheu.
    private readonly receive: (limit: number) => number,
  ) {}

  // A placa tocou a campainha.
  onInterrupt(): void {
    // TODO
  }

  // Um turno. Devolve quantos quadros recolheu.
  poll(budget: number): number {
    return -1; // TODO
  }
}
