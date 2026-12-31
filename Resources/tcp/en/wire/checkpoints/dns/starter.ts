// A question to the DNS, and the addresses in the answer.
//
// Already defined, ready to use:
//   textBytes(text), ipText(bytes), writeU16(n), readU16(bytes, at)

function buildQuery(id: number, name: string): number[] {
  return []; // TODO
}

// null if it is not the answer to the question id, or if it was cut.
function parseAnswer(bytes: number[], id: number): string[] | null {
  return ['']; // TODO
}
