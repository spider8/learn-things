// Testes do checkpoint line. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("O passo de A até B", (t, P) => {
  t.expect("subtract([7, 6], [3, 3])", () => near(P.subtract([7, 6], [3, 3]), [4, 3]), [4, 3]);
  t.expect("subtract([300, 160], [60, 90])", () => near(P.subtract([300, 160], [60, 90]), [240, 70]), [240, 70]);
});

test("A ordem importa", (t, P) => {
  t.expect("de B de volta a A: subtract([3, 3], [7, 6])", () => near(P.subtract([3, 3], [7, 6]), [-4, -3]), [-4, -3]);
  t.expect("subtract([5, 5], [5, 5])", () => near(P.subtract([5, 5], [5, 5]), [0, 0]), [0, 0]);
});

test("Pitágoras", (t, P) => {
  t.expect("lengthOf([4, 3])", () => near(P.lengthOf([4, 3]), 5), 5);
  t.expect("um comprimento nunca é negativo: lengthOf([-4, -3])", () => near(P.lengthOf([-4, -3]), 5), 5);
  t.expect("lengthOf([1, 1])", () => near(P.lengthOf([1, 1]), 1.414214), 1.414214);
});

test("Só para o lado, só para baixo", (t, P) => {
  t.expect("lengthOf([-12, 0])", () => near(P.lengthOf([-12, 0]), 12), 12);
  t.expect("lengthOf([0, 9])", () => near(P.lengthOf([0, 9]), 9), 9);
  t.expect("lengthOf([0, 0])", () => near(P.lengthOf([0, 0]), 0), 0);
});

test("O comprimento de um segmento", (t, P) => {
  t.expect("lengthOf(subtract([7, 6], [3, 3]))", () => near(P.lengthOf(P.subtract([7, 6], [3, 3])), 5), 5);
  t.expect("lengthOf(subtract([300, 160], [60, 90]))", () => near(P.lengthOf(P.subtract([300, 160], [60, 90])), 250), 250);
});

test("Três componentes", (t, P) => {
  t.expect("subtract([4, 6, 9], [1, 2, 3])", () => near(P.subtract([4, 6, 9], [1, 2, 3]), [3, 4, 6]), [3, 4, 6]);
  t.expect("4 + 9 + 36 = 49: lengthOf([2, 3, 6])", () => near(P.lengthOf([2, 3, 6]), 7), 7);
});

test("Os pontos ficam onde estavam", (t, P) => {
  t.do("const a = [3, 3], b = [7, 6]", () => {});
  const a = [3, 3], b = [7, 6];
  t.expect("subtract(b, a)", () => near(P.subtract(b, a), [4, 3]), [4, 3]);
  t.expect("a e b depois da chamada: [a, b]", () => near([a, b], [[3, 3], [7, 6]]), [[3, 3], [7, 6]]);
  t.expect("a raiz de 49 + 36: lengthOf(b)", () => near(P.lengthOf(b), 9.219544), 9.219544);
  t.expect("b depois de lengthOf(b): b", () => near(b, [7, 6]), [7, 6]);
});

test("Frações, negativos e listas mais longas", (t, P) => {
  t.expect("subtract([0.5, -2.25, 1200], [1.25, -4, 200])", () => near(P.subtract([0.5, -2.25, 1200], [1.25, -4, 200]), [-0.75, 1.75, 1000]), [-0.75, 1.75, 1000]);
  t.expect("qualquer quantidade de componentes: subtract([5, 6, 7, 8, 9], [1, 1, 1, 1, 1])", () => near(P.subtract([5, 6, 7, 8, 9], [1, 1, 1, 1, 1]), [4, 5, 6, 7, 8]), [4, 5, 6, 7, 8]);
  t.expect("lengthOf([0.3, 0.4])", () => near(P.lengthOf([0.3, 0.4]), 0.5), 0.5);
  t.expect("lengthOf([600, 800])", () => near(P.lengthOf([600, 800]), 1000), 1000);
  t.expect("a raiz de nove vezes 1: lengthOf([1, 1, 1, 1, 1, 1, 1, 1, 1])", () => near(P.lengthOf([1, 1, 1, 1, 1, 1, 1, 1, 1]), 3), 3);
});
