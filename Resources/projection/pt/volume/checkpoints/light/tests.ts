// Testes do checkpoint light. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Comprimento 1", (t, P) => {
  t.expect("normalize([3, 0, 4])", () => near(P.normalize([3, 0, 4]), [0.6, 0, 0.8]), [0.6, 0, 0.8]);
  t.expect("normalize([0, 0, -2])", () => near(P.normalize([0, 0, -2]), [0, 0, -1]), [0, 0, -1]);
  t.expect("menor que 1, ele cresce: normalize([0.3, 0, 0.4])", () => near(P.normalize([0.3, 0, 0.4]), [0.6, 0, 0.8]), [0.6, 0, 0.8]);
});

test("Sem direção, sem divisão por zero", (t, P) => {
  t.expect("normalize([0, 0, 0])", () => near(P.normalize([0, 0, 0]), [0, 0, 0]), [0, 0, 0]);
  t.expect("uma face sem normal fica com a parcela ambiente: shade([0, 0, 0], [0, 0, 1], 0.2)", () => near(P.shade([0, 0, 0], [0, 0, 1], 0.2), 0.2), 0.2);
});

test("De frente para a luz", (t, P) => {
  t.expect("shade([0, 0, 1], [0, 0, 1], 0.2)", () => near(P.shade([0, 0, 1], [0, 0, 1], 0.2), 1), 1);
  t.expect("shade([0, 0, 1], [0, 0, 1], 0)", () => near(P.shade([0, 0, 1], [0, 0, 1], 0), 1), 1);
});

test("De costas: só a parcela ambiente", (t, P) => {
  t.expect("nunca mais escuro que a luz ambiente: shade([0, 0, 1], [0, 0, -1], 0.2)", () => near(P.shade([0, 0, 1], [0, 0, -1], 0.2), 0.2), 0.2);
  t.expect("de perfil para a luz: shade([0, 0, 1], [1, 0, 0], 0.2)", () => near(P.shade([0, 0, 1], [1, 0, 0], 0.2), 0.2), 0.2);
  t.expect("shade([0, 0, 1], [0, 0, -1], 0)", () => near(P.shade([0, 0, 1], [0, 0, -1], 0), 0), 0);
});

test("A 60°: metade da parcela direta", (t, P) => {
  t.expect("0,2 + 0,8 × 0,5: shade([0, 0, 1], [0, 0.866025, 0.5], 0.2)", () => near(P.shade([0, 0, 1], [0, 0.866025, 0.5], 0.2), 0.6), 0.6);
  t.expect("shade([0, 0, 1], [0, 1, 1], 0)", () => near(P.shade([0, 0, 1], [0, 1, 1], 0), 0.707107), 0.707107);
});

test("Uma parede iluminada de lado", (t, P) => {
  t.expect("a luz vem de frente para a parede: shade([1, 0, 0], [1, 0, 0], 0.2)", () => near(P.shade([1, 0, 0], [1, 0, 0], 0.2), 1), 1);
  t.expect("a 30° da normal: 0,2 + 0,8 × 0,866: shade([0, 1, 0], [0, 0.866025, 0.5], 0.2)", () => near(P.shade([0, 1, 0], [0, 0.866025, 0.5], 0.2), 0.89282), 0.89282);
  t.expect("a parede oposta fica só com a parcela ambiente: shade([-1, 0, 0], [1, 0, 1], 0.2)", () => near(P.shade([-1, 0, 0], [1, 0, 1], 0.2), 0.2), 0.2);
});

test("Vetores mais longos, o mesmo tom", (t, P) => {
  t.expect("shade([0, 0, 5], [0, 0, 9], 0.2)", () => near(P.shade([0, 0, 5], [0, 0, 9], 0.2), 1), 1);
  t.expect("shade([0, 0, 40], [0, 8.66025, 5], 0.2)", () => near(P.shade([0, 0, 40], [0, 8.66025, 5], 0.2), 0.6), 0.6);
});

test("O vetor fica como estava", (t, P) => {
  t.do("const v = [3, 0, 4]", () => {});
  const v = [3, 0, 4];
  t.do("normalize(v)", () => {});
  P.normalize(v);
  t.expect("v depois da chamada: v", () => near(v, [3, 0, 4]), [3, 0, 4]);
  t.do("const zero = [0, 0, 0]", () => {});
  const zero = [0, 0, 0];
  t.expect("uma cópia, não a mesma lista: normalize(zero) === zero", () => near(P.normalize(zero) === zero, false), false);
  t.expect("tudo ambiente: toda face com o brilho máximo: shade([0, 0, 1], [0, 0, -1], 1)", () => near(P.shade([0, 0, 1], [0, 0, -1], 1), 1), 1);
});

test("Vetores que apontam para baixo ou no meio", (t, P) => {
  t.expect("normalize([1, 2, 2])", () => near(P.normalize([1, 2, 2]), [0.333333, 0.666667, 0.666667]), [0.333333, 0.666667, 0.666667]);
  t.expect("uma base iluminada por baixo: shade([0, 0, -1], [0, 0, -1], 0.2)", () => near(P.shade([0, 0, -1], [0, 0, -1], 0.2), 1), 1);
  t.expect("0,2 + 0,8 × 0,64: shade([0.6, 0, 0.8], [0, -0.6, 0.8], 0.2)", () => near(P.shade([0.6, 0, 0.8], [0, -0.6, 0.8], 0.2), 0.712), 0.712);
});
