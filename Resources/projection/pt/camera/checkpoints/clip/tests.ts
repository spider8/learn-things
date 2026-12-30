// Testes do checkpoint clip. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Inteiro à frente: fica como está", (t, P) => {
  t.expect("clipSegment([0, 0, 2], [4, 2, 6], 1)", () => near(P.clipSegment([0, 0, 2], [4, 2, 6], 1), [[0, 0, 2], [4, 2, 6]]), [[0, 0, 2], [4, 2, 6]]);
  t.expect("em cima do plano conta como à frente: clipSegment([1, 1, 1], [2, 2, 5], 1)", () => near(P.clipSegment([1, 1, 1], [2, 2, 5], 1), [[1, 1, 1], [2, 2, 5]]), [[1, 1, 1], [2, 2, 5]]);
  t.expect("deitado sobre o plano: nada a dividir: clipSegment([0, 0, 1], [5, 0, 1], 1)", () => near(P.clipSegment([0, 0, 1], [5, 0, 1], 1), [[0, 0, 1], [5, 0, 1]]), [[0, 0, 1], [5, 0, 1]]);
});

test("Inteiro atrás: nada a desenhar", (t, P) => {
  t.expect("clipSegment([0, 0, -3], [1, 1, 0.5], 1)", () => near(P.clipSegment([0, 0, -3], [1, 1, 0.5], 1), null), null);
  t.expect("clipPolygon([[0, 0, -3], [1, 1, 0.5], [2, 0, 0]], 1)", () => near(P.clipPolygon([[0, 0, -3], [1, 1, 0.5], [2, 0, 0]], 1), []), []);
  t.expect("a mesma face, 4 mais à frente: ela inteira: clipPolygon([[0, 0, 1], [1, 1, 4.5], [2, 0, 4]], 1)", () => near(P.clipPolygon([[0, 0, 1], [1, 1, 4.5], [2, 0, 4]], 1), [[0, 0, 1], [1, 1, 4.5], [2, 0, 4]]), [[0, 0, 1], [1, 1, 4.5], [2, 0, 4]]);
});

test("Atravessa: termina na interseção", (t, P) => {
  t.expect("a dois terços do caminho de a até b: clipSegment([0, 0, -1], [6, 3, 2], 1)", () => near(P.clipSegment([0, 0, -1], [6, 3, 2], 1), [[4, 2, 1], [6, 3, 2]]), [[4, 2, 1], [6, 3, 2]]);
});

test("As pontas mantêm a ordem", (t, P) => {
  t.expect("clipSegment([6, 3, 2], [0, 0, -1], 1)", () => near(P.clipSegment([6, 3, 2], [0, 0, -1], 1), [[6, 3, 2], [4, 2, 1]]), [[6, 3, 2], [4, 2, 1]]);
  t.expect("outro plano próximo: clipSegment([0, 0, 0], [0, 8, 4], 2)", () => near(P.clipSegment([0, 0, 0], [0, 8, 4], 2), [[0, 4, 2], [0, 8, 4]]), [[0, 4, 2], [0, 8, 4]]);
  t.expect("a ponta na profundidade 1 está atrás deste plano: clipSegment([0, 8, 4], [0, 2, 1], 2)", () => near(P.clipSegment([0, 8, 4], [0, 2, 1], 2), [[0, 8, 4], [0, 4, 2]]), [[0, 8, 4], [0, 4, 2]]);
});

test("Um canto atrás: o triângulo ganha um canto", (t, P) => {
  t.expect("clipPolygon([[0, 0, 3], [4, 0, 3], [2, 0, -1]], 1)", () => near(P.clipPolygon([[0, 0, 3], [4, 0, 3], [2, 0, -1]], 1), [[0, 0, 3], [4, 0, 3], [3, 0, 1], [1, 0, 1]]), [[0, 0, 3], [4, 0, 3], [3, 0, 1], [1, 0, 1]]);
});

test("Dois cantos atrás: um triângulo menor", (t, P) => {
  t.expect("clipPolygon([[0, 0, 3], [4, 0, -1], [-4, 0, -1]], 1)", () => near(P.clipPolygon([[0, 0, 3], [4, 0, -1], [-4, 0, -1]], 1), [[0, 0, 3], [2, 0, 1], [-2, 0, 1]]), [[0, 0, 3], [2, 0, 1], [-2, 0, 1]]);
});

test("Inteiro à frente: o mesmo polígono", (t, P) => {
  t.expect("clipPolygon([[0, 0, 2], [4, 0, 2], [4, 3, 6], [0, 3, 6]], 1)", () => near(P.clipPolygon([[0, 0, 2], [4, 0, 2], [4, 3, 6], [0, 3, 6]], 1), [[0, 0, 2], [4, 0, 2], [4, 3, 6], [0, 3, 6]]), [[0, 0, 2], [4, 0, 2], [4, 3, 6], [0, 3, 6]]);
});

test("Cantos exatamente sobre o plano ficam", (t, P) => {
  t.expect("em cima do plano conta como à frente: clipPolygon([[0, 0, 1], [4, 0, 1], [4, 3, 6]], 1)", () => near(P.clipPolygon([[0, 0, 1], [4, 0, 1], [4, 3, 6]], 1), [[0, 0, 1], [4, 0, 1], [4, 3, 6]]), [[0, 0, 1], [4, 0, 1], [4, 3, 6]]);
});

test("Uma face contra outro plano próximo", (t, P) => {
  t.expect("clipPolygon([[0, 0, 4], [4, 0, 4], [2, 0, 0]], 2)", () => near(P.clipPolygon([[0, 0, 4], [4, 0, 4], [2, 0, 0]], 2), [[0, 0, 4], [4, 0, 4], [3, 0, 2], [1, 0, 2]]), [[0, 0, 4], [4, 0, 4], [3, 0, 2], [1, 0, 2]]);
  t.expect("à frente do olho, mas mais perto que o plano: clipPolygon([[0, 0, 1], [4, 0, 1], [4, 3, 1.5]], 2)", () => near(P.clipPolygon([[0, 0, 1], [4, 0, 1], [4, 3, 1.5]], 2), []), []);
});

test("Recortar primeiro, dividir depois", (t, P) => {
  t.do("const visible = clipSegment([0, 0, -1], [6, 3, 2], 1) ?? []", () => {});
  const visible = P.clipSegment([0, 0, -1], [6, 3, 2], 1) ?? [];
  t.expect("toda profundidade vale pelo menos 1 na hora da divisão: visible.map(point => projectPerspective(point, 200, [320, 200]))", () => near(visible.map(point => P.projectPerspective(point, 200, [320, 200])), [[1120, -200], [920, -100]]), [[1120, -200], [920, -100]]);
});

test("Um plano próximo em 0,5", (t, P) => {
  t.expect("clipSegment([0, 0, 0.25], [1, 0, 0.75], 0.5)", () => near(P.clipSegment([0, 0, 0.25], [1, 0, 0.75], 0.5), [[0.5, 0, 0.5], [1, 0, 0.75]]), [[0.5, 0, 0.5], [1, 0, 0.75]]);
  t.expect("clipPolygon([[0, 0, 0.75], [1, 0, 0.75], [0.5, 0, 0.25]], 0.5)", () => near(P.clipPolygon([[0, 0, 0.75], [1, 0, 0.75], [0.5, 0, 0.25]], 0.5), [[0, 0, 0.75], [1, 0, 0.75], [0.75, 0, 0.5], [0.25, 0, 0.5]]), [[0, 0, 0.75], [1, 0, 0.75], [0.75, 0, 0.5], [0.25, 0, 0.5]]);
});

test("O canto 0 atrás, e uma face de seis cantos", (t, P) => {
  t.expect("a aresta 0 → 1 vem primeiro, e o canto dela também: clipPolygon([[2, 0, -1], [0, 0, 3], [4, 0, 3]], 1)", () => near(P.clipPolygon([[2, 0, -1], [0, 0, 3], [4, 0, 3]], 1), [[1, 0, 1], [0, 0, 3], [4, 0, 3], [3, 0, 1]]), [[1, 0, 1], [0, 0, 3], [4, 0, 3], [3, 0, 1]]);
  t.expect("clipPolygon([[0, 0, 2], [2, 0, 2], [3, 1, 2], [2, 2, 2], [0, 2, 2], [-1, 1, 2]], 1)", () => near(P.clipPolygon([[0, 0, 2], [2, 0, 2], [3, 1, 2], [2, 2, 2], [0, 2, 2], [-1, 1, 2]], 1), [[0, 0, 2], [2, 0, 2], [3, 1, 2], [2, 2, 2], [0, 2, 2], [-1, 1, 2]]), [[0, 0, 2], [2, 0, 2], [3, 1, 2], [2, 2, 2], [0, 2, 2], [-1, 1, 2]]);
});

test("O que ela recebe não é cortado", (t, P) => {
  t.do("const a = [0, 0, -1], b = [6, 3, 2], face = [[0, 0, 3], [4, 0, -1], [-4, 0, -1]]", () => {});
  const a = [0, 0, -1], b = [6, 3, 2], face = [[0, 0, 3], [4, 0, -1], [-4, 0, -1]];
  t.expect("clipSegment(a, b, 1)", () => near(P.clipSegment(a, b, 1), [[4, 2, 1], [6, 3, 2]]), [[4, 2, 1], [6, 3, 2]]);
  t.expect("as duas pontas depois da chamada: a câmera pode recuar: [a, b]", () => near([a, b], [[0, 0, -1], [6, 3, 2]]), [[0, 0, -1], [6, 3, 2]]);
  t.expect("clipPolygon(face, 1)", () => near(P.clipPolygon(face, 1), [[0, 0, 3], [2, 0, 1], [-2, 0, 1]]), [[0, 0, 3], [2, 0, 1], [-2, 0, 1]]);
  t.expect("a face depois da chamada: face", () => near(face, [[0, 0, 3], [4, 0, -1], [-4, 0, -1]]), [[0, 0, 3], [4, 0, -1], [-4, 0, -1]]);
});
