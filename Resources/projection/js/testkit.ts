/* O que os testes das peças usam além das peças. Roda depois de reference.ts. */

/* A tolerância das comparações: as contas passam por senos, cossenos e raízes, e 0,1 + 0,2 já não
   é 0,3 em ponto flutuante. */
const TOLERANCE = 1e-6;

/* Compara números com tolerância dentro de listas e objetos. Um número dentro da tolerância volta
   como o esperado, e o teste o aceita; fora dela volta arredondado, para a tela mostrar o
   primeiro valor que divergiu sem quinze casas decimais. */
function near(value: unknown, expected: unknown): unknown {
  if (typeof value === 'number' && typeof expected === 'number') {
    if (Math.abs(value - expected) <= TOLERANCE) return expected;
    return Number.isFinite(value) ? Number(value.toFixed(6)) : value;
  }
  if (Array.isArray(value) && Array.isArray(expected)) {
    return value.map((item, i) => near(item, expected[i]));
  }
  if (value && expected && typeof value === 'object' && typeof expected === 'object') {
    const out: Record<string, unknown> = {};
    for (const key of Object.keys(value)) out[key] = near((value as any)[key], (expected as any)[key]);
    return out;
  }
  return value;
}

/* Guarda no passo do teste o ponto pedido e o que a peça devolveu: é o que a tela desenha ao lado
   do passo. O harness faz o mesmo com a referência e entrega os dois. */
function pictured<T>(t: TestContext, point: Vec3, value: T): T {
  if (t.current) t.current.snap = __tests.plain({ point, value });
  return value;
}
