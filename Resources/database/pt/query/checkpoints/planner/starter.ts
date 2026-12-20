// O planner escolhe como ler cada tabela, antes de ler qualquer linha. Prontos: compareValues,
// conjuncts e os tipos Source, Access, Bound, JoinPlan, Expr e OrderTerm.

// Como ler `source`, dados os termos do WHERE (cada um encaixado nas colunas da tabela),
// as posições das colunas que a consulta lê, e o ORDER BY.
function planAccess(source: Source, terms: Expr[], needed: number[], orderBy: OrderTerm[]): Access {
  // TODO
  return { kind: 'scan', index: null, low: null, high: null, covering: false, ordered: false, explain: '' };
}

// Como achar, para cada linha de fora, as linhas de `source` que batem. No `on`, as colunas antes
// de `outerWidth` são de fora e as dali em diante são de `source`.
function planJoin(source: Source, on: Expr | null, outerWidth: number): JoinPlan {
  // TODO
  return { kind: 'loop', index: null, outerKey: null, innerColumn: -1, explain: '' };
}
