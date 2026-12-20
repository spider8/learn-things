// A query runs as a tree of operators, each handing out one row at a time: open() starts (or
// starts again), next() returns the next row or null, close() lets go. Ready: compareValues,
// truth, and the types Expr, Row, ColumnRef, Operator and OrderTerm.

// The value of an expression for one row: a number, a text, or null (NULL, unknown).
function evaluate(expr: Expr, row: Row): Value {
  return null; // TODO
}

// The rows of `child` whose condition is true.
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

// One value per expression for each row of `child`, under the given names.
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

// The rows of `child` in the order of `keys`; ties keep the order they came in.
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

// The first `count` rows of `child`, without asking it for one more.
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
