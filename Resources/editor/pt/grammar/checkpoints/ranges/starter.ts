// O trecho em que um operador trabalha, a partir do cursor e do movimento, ou null se for vazio.
function operatorRange(doc: Doc, from: Pos, m: Motion, op: string, key: string): Range | null {
  return { kind: 'chars', start: from, end: m.to };
}
