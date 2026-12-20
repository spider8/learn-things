// Afinidade: a classe de armazenamento que uma coluna prefere, a partir do tipo com que foi
// declarada, e as conversões que o SQLite faz antes de guardar um valor ou comparar dois.
// Prontos: numberText e SQLError.

// A afinidade de um tipo declarado: a primeira das cinco regras que bate. Numa tabela STRICT,
// ANY é BLOB.
function typeAffinity(type: string, strict: boolean): Affinity {
  return 'BLOB'; // TODO
}

// O valor convertido para a classe que a afinidade prefere, quando converte sem perder nada; se
// não, o mesmo valor.
function applyAffinity(value: Value, affinity: Affinity): Value {
  return value; // TODO
}

// A afinidade que os dois lados de uma comparação tomam, a partir da afinidade de cada lado (null
// quando o lado não é uma coluna), ou null quando nada converte.
function compareAffinity(left: Affinity | null, right: Affinity | null): Affinity | null {
  return null; // TODO
}

// O valor que a coluna em `position` guarda. Lança SQLError para um rowid que não é inteiro, e
// numa tabela STRICT para um valor que não cabe no tipo declarado.
function storeValue(table: TableInfo, position: number, value: Value): Value {
  return value; // TODO
}
