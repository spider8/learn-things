// Testes do checkpoint visibility. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Produto escalar", (t, P) => {
  t.expect("4 + 10 + 18: dot([1, 2, 3], [4, 5, 6])", () => near(P.dot([1, 2, 3], [4, 5, 6]), 32), 32);
  t.expect("perpendiculares: dot([1, 0, 0], [0, 1, 0])", () => near(P.dot([1, 0, 0], [0, 1, 0]), 0), 0);
  t.expect("opostos: dot([0, 0, 2], [0, 0, -3])", () => near(P.dot([0, 0, 2], [0, 0, -3]), -6), -6);
});

test("Produto vetorial", (t, P) => {
  t.expect("cross([1, 0, 0], [0, 1, 0])", () => near(P.cross([1, 0, 0], [0, 1, 0]), [0, 0, 1]), [0, 0, 1]);
  t.expect("trocar os dois vira o resultado: cross([0, 1, 0], [1, 0, 0])", () => near(P.cross([0, 1, 0], [1, 0, 0]), [0, 0, -1]), [0, 0, -1]);
  t.expect("cross([1, 2, 3], [4, 5, 6])", () => near(P.cross([1, 2, 3], [4, 5, 6]), [-3, 6, -3]), [-3, 6, -3]);
});

test("O produto vetorial é perpendicular aos dois", (t, P) => {
  t.do("const a = [2, -1, 4], b = [3, 5, -2]", () => {});
  const a = [2, -1, 4], b = [3, 5, -2];
  t.expect("[dot(cross(a, b), a), dot(cross(a, b), b)]", () => near([P.dot(P.cross(a, b), a), P.dot(P.cross(a, b), b)], [0, 0]), [0, 0]);
  t.expect("o comprimento é a área entre os dois: cross([2, 0, 0], [0, 3, 0])", () => near(P.cross([2, 0, 0], [0, 3, 0]), [0, 0, 6]), [0, 0, 6]);
});

test("A normal do tampo aponta para cima", (t, P) => {
  t.expect("faceNormal([0, 0, 5], [2, 0, 5], [2, 3, 5])", () => near(P.faceNormal([0, 0, 5], [2, 0, 5], [2, 3, 5]), [0, 0, 6]), [0, 0, 6]);
});

test("A ordem inversa vira a normal", (t, P) => {
  t.expect("faceNormal([2, 3, 5], [2, 0, 5], [0, 0, 5])", () => near(P.faceNormal([2, 3, 5], [2, 0, 5], [0, 0, 5]), [0, 0, -6]), [0, 0, -6]);
  t.expect("a base, vista por baixo: faceNormal([0, 0, 0], [0, 3, 0], [2, 3, 0])", () => near(P.faceNormal([0, 0, 0], [0, 3, 0], [2, 3, 0]), [0, 0, -6]), [0, 0, -6]);
});

test("De frente, de costas e de perfil", (t, P) => {
  t.expect("isFacing([0, 0, 6], [1, 1, 1])", () => near(P.isFacing([0, 0, 6], [1, 1, 1]), true), true);
  t.expect("isFacing([0, 0, -6], [1, 1, 1])", () => near(P.isFacing([0, 0, -6], [1, 1, 1]), false), false);
  t.expect("de perfil: o produto é zero: isFacing([1, -1, 0], [1, 1, 1])", () => near(P.isFacing([1, -1, 0], [1, 1, 1]), false), false);
  t.expect("também de perfil: o que sobra é só arredondamento: isFacing([0.1, 0.2, -0.3], [1, 1, 1])", () => near(P.isFacing([0.1, 0.2, -0.3], [1, 1, 1]), false), false);
  t.expect("uma face minúscula virada para o olho continua de frente: isFacing([0, 0, 0.001], [1, 1, 1])", () => near(P.isFacing([0, 0, 0.001], [1, 1, 1]), true), true);
});

test("A resposta depende de onde o olho está", (t, P) => {
  t.expect("o olho está do outro lado da parede: isFacing([2, 0, 0], [-3, 4, 5])", () => near(P.isFacing([2, 0, 0], [-3, 4, 5]), false), false);
  t.expect("a base, com o olho abaixo do chão: isFacing([0, 0, -6], [1, 1, -1])", () => near(P.isFacing([0, 0, -6], [1, 1, -1]), true), true);
});

test("Uma caixa vista de cima mostra três faces", (t, P) => {
  t.do("const shape = box(2, 3, 5)", () => {});
  const shape = P.box(2, 3, 5);
  const seen = face => { const [a, b, c] = face.map(i => shape.vertices[i]); return P.isFacing(P.faceNormal(a, b, c), [1, 1, 1]); };
  t.expect("o tampo e as duas paredes do lado do olho: shape.faces.map(seen)", () => near(shape.faces.map(seen), [false, true, false, true, true, false]), [false, true, false, true, true, false]);
});

test("O mais distante primeiro", (t, P) => {
  t.expect("paintOrder([30, 80, 50])", () => near(P.paintOrder([30, 80, 50]), [1, 2, 0]), [1, 2, 0]);
  t.expect("paintOrder([5])", () => near(P.paintOrder([5]), [0]), [0]);
  t.expect("paintOrder([])", () => near(P.paintOrder([]), []), []);
});

test("O empate mantém a ordem original", (t, P) => {
  t.do("const depths = [10, 20, 10, 20]", () => {});
  const depths = [10, 20, 10, 20];
  t.expect("paintOrder(depths)", () => near(P.paintOrder(depths), [1, 3, 0, 2]), [1, 3, 0, 2]);
  t.expect("a lista depois da chamada: depths", () => near(depths, [10, 20, 10, 20]), [10, 20, 10, 20]);
});

test("Produtos com fração", (t, P) => {
  t.expect("0,5 + 0,5 − 1,5: dot([0.5, 2, 1], [1, 0.25, -1.5])", () => near(P.dot([0.5, 2, 1], [1, 0.25, -1.5]), -0.5), -0.5);
  t.expect("cross([0.5, 0, 2], [0, 1.5, 0])", () => near(P.cross([0.5, 0, 2], [0, 1.5, 0]), [-3, 0, 0.75]), [-3, 0, 0.75]);
  t.expect("as arestas são (2, 0, 0) e (0, 1, 0,5): faceNormal([-1, -0.5, 0], [1, -0.5, 0], [-1, 0.5, 0.5])", () => near(P.faceNormal([-1, -0.5, 0], [1, -0.5, 0], [-1, 0.5, 0.5]), [0, -1, 2]), [0, -1, 2]);
});

test("Os comprimentos participam do sinal", (t, P) => {
  t.expect("4 − 3 é positivo: isFacing([1, -1, 0], [4, 3, 0])", () => near(P.isFacing([1, -1, 0], [4, 3, 0]), true), true);
  t.expect("3 − 2 é positivo: isFacing([3, -1, 0], [1, 2, 1])", () => near(P.isFacing([3, -1, 0], [1, 2, 1]), true), true);
  t.expect("um olho muito perto do tampo: isFacing([0, 0, 6], [0, 0, 0.4])", () => near(P.isFacing([0, 0, 6], [0, 0, 0.4]), true), true);
  t.expect("o olho na altura do tampo o vê de perfil: isFacing([0, 0, 6], [3, 4, 0])", () => near(P.isFacing([0, 0, 6], [3, 4, 0]), false), false);
});

test("Muitas profundidades, algumas atrás do olho", (t, P) => {
  t.expect("paintOrder([-1, 2.5, 2.25, 0, -3, 12, 1, 0.5, 100])", () => near(P.paintOrder([-1, 2.5, 2.25, 0, -3, 12, 1, 0.5, 100]), [8, 5, 1, 2, 6, 7, 3, 0, 4]), [8, 5, 1, 2, 6, 7, 3, 0, 4]);
});
