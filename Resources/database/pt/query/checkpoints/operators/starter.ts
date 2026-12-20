// Uma consulta roda como uma árvore de operadores, cada um entregando uma linha por vez: open() começa (ou
// recomeça), next() devolve a próxima linha ou null, close() solta. Prontos: compareValues,
// truth, e os tipos Expr, Row, ColumnRef, Operator e OrderTerm.

// O valor de uma expressão para uma linha: um número, um texto, ou null (NULL, desconhecido).
function evaluate(expr: Expr, row: Row): Value {
  return null; // TODO
}

// As linhas de `child` cuja condição é verdadeira.
class Filter implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly predicate: Expr) {
    this.columns = child.columns;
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

// Um valor por expressão para cada linha de `child`, com os nomes dados.
class Project implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly exprs: Expr[], names: string[]) {
    this.columns = names.map(name => ({ table: '', name }));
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

// As linhas de `child` na ordem de `keys`; os empates ficam na ordem em que chegaram.
class Sort implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly keys: OrderTerm[]) {
    this.columns = child.columns;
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

// As primeiras `count` linhas de `child`, sem pedir uma a mais.
class Limit implements Operator {
  readonly columns: ColumnRef[];

  constructor(readonly child: Operator, readonly count: number) {
    this.columns = child.columns;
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
