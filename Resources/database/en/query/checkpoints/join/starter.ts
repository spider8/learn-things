// Joins combine each row from outside with the matching rows inside; grouping keeps one entry
// per group. Ready: evaluate, truth, compareValues, compareKeys and the types of the operators.

// Every pair (outside, inside) whose `on` is true; with `on` null, every pair.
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

// The pairs whose outerKey (over the outside row) equals innerKey (over the inside row),
// reading the inside once into a hash table.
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

// One row per group: the values of the keys, then one value per aggregate, groups in key order.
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
