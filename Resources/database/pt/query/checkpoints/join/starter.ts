// Junções combinam cada linha de fora com as linhas de dentro que batem; agrupar guarda uma entrada
// por grupo. Prontos: evaluate, truth, compareValues, compareKeys e os tipos dos operadores.

// Todo par (fora, dentro) cujo `on` é verdadeiro; com `on` null, todos os pares.
class NestedLoopJoin implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly outer: Operator, readonly inner: Operator, readonly on: Expr | null) {
    this.columns = [...outer.columns, ...inner.columns];
  }

  open(): void {
    // TODO
  }

  next(): Row | null {
    return null; // TODO
  }

  close(): void {
    // TODO
  }
}

// Os pares cujo outerKey (sobre a linha de fora) é igual ao innerKey (sobre a linha de dentro),
// lendo o lado de dentro uma vez só para uma tabela de hash.
class HashJoin implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly outer: Operator, readonly inner: Operator, readonly outerKey: Expr, readonly innerKey: Expr) {
    this.columns = [...outer.columns, ...inner.columns];
  }

  open(): void {
    // TODO
  }

  next(): Row | null {
    return null; // TODO
  }

  close(): void {
    // TODO
  }
}

// Uma linha por grupo: os valores das chaves, depois um valor por agregação, grupos na ordem da chave.
class GroupBy implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly keys: Expr[], readonly aggregates: Aggregate[]) {
    this.columns = [
      ...keys.map((k, i) => ({ table: '', name: k.kind === 'column' ? k.name : `key${i + 1}` })),
      ...aggregates.map(a => ({ table: '', name: `${a.fn}(${a.arg ? (a.arg.kind === 'column' ? a.arg.name : '…') : '*'})` })),
    ];
  }

  open(): void {
    // TODO
  }

  next(): Row | null {
    return null; // TODO
  }

  close(): void {
    // TODO
  }
}
