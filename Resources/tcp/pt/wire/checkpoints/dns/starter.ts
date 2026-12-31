// Uma pergunta ao DNS, e os endereços da resposta.
//
// Já definidos, prontos para usar:
//   textBytes(text), ipText(bytes), writeU16(n), readU16(bytes, at)

function buildQuery(id: number, name: string): number[] {
  return []; // TODO
}

// null se não é a resposta da pergunta id, ou se foi cortada.
function parseAnswer(bytes: number[], id: number): string[] | null {
  return ['']; // TODO
}
