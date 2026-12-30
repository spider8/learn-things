// Testes do checkpoint motion. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("As duas pontas", (t, P) => {
  t.expect("lerp(10, 30, 0)", () => near(P.lerp(10, 30, 0), 10), 10);
  t.expect("lerp(10, 30, 1)", () => near(P.lerp(10, 30, 1), 30), 30);
});

test("No meio do caminho", (t, P) => {
  t.expect("lerp(10, 30, 0.5)", () => near(P.lerp(10, 30, 0.5), 20), 20);
  t.expect("lerp(10, 30, 0.25)", () => near(P.lerp(10, 30, 0.25), 15), 15);
});

test("Descendo", (t, P) => {
  t.expect("lerp(30, 10, 0.25)", () => near(P.lerp(30, 10, 0.25), 25), 25);
  t.expect("lerp(-4, 4, 0.75)", () => near(P.lerp(-4, 4, 0.75), 2), 2);
});

test("Além das pontas", (t, P) => {
  t.expect("t não é limitado: lerp(10, 30, 1.5)", () => near(P.lerp(10, 30, 1.5), 40), 40);
  t.expect("lerp(10, 30, -0.5)", () => near(P.lerp(10, 30, -0.5), 0), 0);
});

test("Um ponto", (t, P) => {
  t.expect("lerpPoint([0, 0], [8, 4], 0.25)", () => near(P.lerpPoint([0, 0], [8, 4], 0.25), [2, 1]), [2, 1]);
  t.expect("lerpPoint([60, 90], [300, 160], 0.5)", () => near(P.lerpPoint([60, 90], [300, 160], 0.5), [180, 125]), [180, 125]);
});

test("Três coordenadas", (t, P) => {
  t.expect("lerpPoint([0, 0, 0], [2, 4, 8], 0.5)", () => near(P.lerpPoint([0, 0, 0], [2, 4, 8], 0.5), [1, 2, 4]), [1, 2, 4]);
  t.expect("lerpPoint([1, 1, 1], [1, 1, 9], 0.75)", () => near(P.lerpPoint([1, 1, 1], [1, 1, 9], 0.75), [1, 1, 7]), [1, 1, 7]);
});

test("De volta no tempo", (t, P) => {
  t.do("const a = [60, 90], b = [300, 160]", () => {});
  const a = [60, 90], b = [300, 160];
  t.expect("lerpPoint(a, b, 0.75)", () => near(P.lerpPoint(a, b, 0.75), [240, 142.5]), [240, 142.5]);
  t.expect("um t anterior, pedido depois: lerpPoint(a, b, 0.25)", () => near(P.lerpPoint(a, b, 0.25), [120, 107.5]), [120, 107.5]);
  t.expect("a e b depois das chamadas: [a, b]", () => near([a, b], [[60, 90], [300, 160]]), [[60, 90], [300, 160]]);
  t.do("const first = lerpPoint(a, b, 0.5)", () => {});
  const first = P.lerpPoint(a, b, 0.5);
  t.do("lerpPoint(a, b, 0)", () => {});
  P.lerpPoint(a, b, 0);
  t.expect("a primeira resposta, depois da segunda chamada: first", () => near(first, [180, 125]), [180, 125]);
});

test("Um ponto além das pontas", (t, P) => {
  t.expect("lerpPoint([0, 0], [8, 4], 1.5)", () => near(P.lerpPoint([0, 0], [8, 4], 1.5), [12, 6]), [12, 6]);
  t.expect("lerpPoint([0, 0], [8, 4], -0.5)", () => near(P.lerpPoint([0, 0], [8, 4], -0.5), [-4, -2]), [-4, -2]);
  t.expect("lerpPoint([3, 5], [8, 4], 0)", () => near(P.lerpPoint([3, 5], [8, 4], 0), [3, 5]), [3, 5]);
  t.expect("lerpPoint([3, 5], [8, 4], 1)", () => near(P.lerpPoint([3, 5], [8, 4], 1), [8, 4]), [8, 4]);
});

test("Frações e negativos", (t, P) => {
  t.expect("0,5 − 1,6 × 0,25: lerp(0.5, -1.1, 0.25)", () => near(P.lerp(0.5, -1.1, 0.25), 0.1), 0.1);
  t.expect("lerpPoint([-0.5, 0.25], [1.5, -0.75], 0.75)", () => near(P.lerpPoint([-0.5, 0.25], [1.5, -0.75], 0.75), [1, -0.5]), [1, -0.5]);
});
