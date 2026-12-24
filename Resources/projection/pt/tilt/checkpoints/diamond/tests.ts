// Testes do checkpoint diamond. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Quatro cantos no chão", (t, P) => {
  t.expect("square(100)", () => near(P.square(100), [[0, 0, 0], [100, 0, 0], [100, 100, 0], [0, 100, 0]]), [[0, 0, 0], [100, 0, 0], [100, 100, 0], [0, 100, 0]]);
});

test("O lado muda o tamanho, não a ordem", (t, P) => {
  t.expect("square(7)[2]", () => near(P.square(7)[2], [7, 7, 0]), [7, 7, 0]);
  t.expect("square(0.5)[3]", () => near(P.square(0.5)[3], [0, 0.5, 0]), [0, 0.5, 0]);
  t.expect("fechar não repete o primeiro canto: square(7).length", () => near(P.square(7).length, 4), 4);
});

test("Cada canto fica a um lado do seguinte", (t, P) => {
  t.do("const corners = square(2)", () => {});
  const corners = P.square(2);
  t.expect("uma diagonal mediria 2,83: [0, 1, 2, 3].map(i => lengthOf(subtract(corners[(i + 1) % 4] ?? [], corners[i] ?? [])))", () => near([0, 1, 2, 3].map(i => P.lengthOf(P.subtract(corners[(i + 1) % 4] ?? [], corners[i] ?? []))), [2, 2, 2, 2]), [2, 2, 2, 2]);
});

test("As arestas de um quadrilátero", (t, P) => {
  t.expect("ringEdges(4)", () => near(P.ringEdges(4), [[0, 1], [1, 2], [2, 3], [3, 0]]), [[0, 1], [1, 2], [2, 3], [3, 0]]);
});

test("Triângulo e pentágono", (t, P) => {
  t.expect("ringEdges(3)", () => near(P.ringEdges(3), [[0, 1], [1, 2], [2, 0]]), [[0, 1], [1, 2], [2, 0]]);
  t.expect("a última aresta volta ao canto 0: ringEdges(5)[4]", () => near(P.ringEdges(5)[4], [4, 0]), [4, 0]);
  t.expect("ringEdges(5).length", () => near(P.ringEdges(5).length, 5), 5);
});

test("O losango na tela", (t, P) => {
  t.expect("square(100).map(corner => projectIso(corner))", () => near(P.square(100).map(corner => P.projectIso(corner)), [[0, 0], [86.60254, 50], [0, 100], [-86.60254, 50]]), [[0, 0], [86.60254, 50], [0, 100], [-86.60254, 50]]);
});

test("O contorno passa uma vez por cada canto", (t, P) => {
  t.expect("onde cada aresta começa: ringEdges(4).map(edge => edge[0])", () => near(P.ringEdges(4).map(edge => edge[0]), [0, 1, 2, 3]), [0, 1, 2, 3]);
  t.expect("onde cada aresta termina: ringEdges(4).map(edge => edge[1])", () => near(P.ringEdges(4).map(edge => edge[1]), [1, 2, 3, 0]), [1, 2, 3, 0]);
});
