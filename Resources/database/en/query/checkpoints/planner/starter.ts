// The planner picks how to read each table, before any row is read. Ready: compareValues,
// conjuncts and the types Source, Access, Bound, JoinPlan, Expr and OrderTerm.

// How to read `source`, given the terms of the WHERE (each bound to the columns of the table),
// the positions of the columns the query reads, and the ORDER BY.
function planAccess(source: Source, terms: Expr[], needed: number[], orderBy: OrderTerm[]): Access {
  // TODO
  return { kind: 'scan', index: null, low: null, high: null, covering: false, ordered: false, explain: '' };
}

// How to find, for each row outside, the matching rows of `source`. In `on`, the columns before
// `outerWidth` are outside and the ones from there on belong to `source`.
function planJoin(source: Source, on: Expr | null, outerWidth: number): JoinPlan {
  // TODO
  return { kind: 'loop', index: null, outerKey: null, innerColumn: -1, explain: '' };
}
