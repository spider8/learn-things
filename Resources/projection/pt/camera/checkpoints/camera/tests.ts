// Testes do checkpoint camera. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("De frente para o eixo Y, na altura do chão", (t, P) => {
  t.expect("cameraBasis(0, 0)", () => near(P.cameraBasis(0, 0), { right: [1, 0, 0], up: [0, 0, 1], forward: [0, -1, 0] }), { right: [1, 0, 0], up: [0, 0, 1], forward: [0, -1, 0] });
});

test("Um quarto de volta", (t, P) => {
  t.expect("cameraBasis(90, 0)", () => near(P.cameraBasis(90, 0), { right: [0, -1, 0], up: [0, 0, 1], forward: [-1, 0, 0] }), { right: [0, -1, 0], up: [0, 0, 1], forward: [-1, 0, 0] });
});

test("Bem de cima", (t, P) => {
  t.expect("sem caso especial e sem NaN: cameraBasis(0, 90)", () => near(P.cameraBasis(0, 90), { right: [1, 0, 0], up: [0, -1, 0], forward: [0, 0, -1] }), { right: [1, 0, 0], up: [0, -1, 0], forward: [0, 0, -1] });
});

test("A vista isométrica", (t, P) => {
  t.expect("cameraBasis(45, 35.26439)", () => near(P.cameraBasis(45, 35.26439), { right: [0.707107, -0.707107, 0], up: [-0.408248, -0.408248, 0.816497], forward: [-0.57735, -0.57735, -0.57735] }), { right: [0.707107, -0.707107, 0], up: [-0.408248, -0.408248, 0.816497], forward: [-0.57735, -0.57735, -0.57735] });
});

test("Três direções de comprimento 1, perpendiculares entre si", (t, P) => {
  t.do("const basis = cameraBasis(20, 50)", () => {});
  const basis = P.cameraBasis(20, 50);
  t.expect("[lengthOf(basis.right), lengthOf(basis.up), lengthOf(basis.forward)]", () => near([P.lengthOf(basis.right), P.lengthOf(basis.up), P.lengthOf(basis.forward)], [1, 1, 1]), [1, 1, 1]);
  t.expect("[dot(basis.right, basis.up), dot(basis.up, basis.forward), dot(basis.forward, basis.right)]", () => near([P.dot(basis.right, basis.up), P.dot(basis.up, basis.forward), P.dot(basis.forward, basis.right)], [0, 0, 0]), [0, 0, 0]);
});

test("Um ponto visto da câmera", (t, P) => {
  t.do("const basis = cameraBasis(0, 0)", () => {});
  const basis = P.cameraBasis(0, 0);
  t.expect("3 à direita, 5 acima, 6 à frente: toCamera([3, 4, 5], [0, 10, 0], basis)", () => near(P.toCamera([3, 4, 5], [0, 10, 0], basis), [3, 5, 6]), [3, 5, 6]);
  t.expect("atrás da câmera a profundidade é negativa: toCamera([0, 20, 0], [0, 10, 0], basis)", () => near(P.toCamera([0, 20, 0], [0, 10, 0], basis), [0, 0, -10]), [0, 0, -10]);
  t.expect("toCamera([0, 10, 0], [0, 10, 0], basis)", () => near(P.toCamera([0, 10, 0], [0, 10, 0], basis), [0, 0, 0]), [0, 0, 0]);
});

test("A câmera recupera o desenho isométrico", (t, P) => {
  t.do("const k = Math.sqrt(1.5)", () => {});
  const k = Math.sqrt(1.5);
  const seen = point => { const [x, y] = P.toCamera(point, [0, 0, 0], P.cameraBasis(45, 35.26439)); return [k * x, -k * y]; };
  t.expect("√1,5 × (x, −y) é projectIso: seen([40, 40, 15])", () => near(seen([40, 40, 15]), [0, 25]), [0, 25]);
  t.expect("seen([40, 0, 0])", () => near(seen([40, 0, 0]), [34.641016, 20]), [34.641016, 20]);
});

test("A esfera: o equador", (t, P) => {
  t.expect("sphere(0, 0)", () => near(P.sphere(0, 0), [1, 0, 0]), [1, 0, 0]);
  t.expect("sphere(Math.PI / 2, 0)", () => near(P.sphere(Math.PI / 2, 0), [0, 1, 0]), [0, 1, 0]);
  t.expect("30° leste: sphere(Math.PI / 6, 0)", () => near(P.sphere(Math.PI / 6, 0), [0.866025, 0.5, 0]), [0.866025, 0.5, 0]);
});

test("A esfera: a latitude e o polo", (t, P) => {
  t.expect("a 60° o paralelo tem metade do raio: sphere(0, Math.PI / 3)", () => near(P.sphere(0, Math.PI / 3), [0.5, 0, 0.866025]), [0.5, 0, 0.866025]);
  t.expect("sphere(1.2, Math.PI / 2)", () => near(P.sphere(1.2, Math.PI / 2), [0, 0, 1]), [0, 0, 1]);
  t.expect("no polo toda longitude é o mesmo ponto: sphere(-2, Math.PI / 2)", () => near(P.sphere(-2, Math.PI / 2), [0, 0, 1]), [0, 0, 1]);
  t.expect("lengthOf(sphere(1.1, -0.7))", () => near(P.lengthOf(P.sphere(1.1, -0.7)), 1), 1);
});

test("O olho anda, o ponto vai para o outro lado", (t, P) => {
  t.do("const basis = cameraBasis(0, 0)", () => {});
  const basis = P.cameraBasis(0, 0);
  t.expect("o olho 2 à direita: 3 − 2 para o lado: toCamera([3, 4, 5], [2, 10, 0], basis)", () => near(P.toCamera([3, 4, 5], [2, 10, 0], basis), [1, 5, 6]), [1, 5, 6]);
  t.expect("o olho 1 acima: 5 − 1 de altura: toCamera([3, 4, 5], [2, 10, 1], basis)", () => near(P.toCamera([3, 4, 5], [2, 10, 1], basis), [1, 4, 6]), [1, 4, 6]);
  t.expect("o ponto menos o olho é (−8,5, −5, −3,5): toCamera([1.5, -2, 0.5], [10, 3, 4], cameraBasis(90, 0))", () => near(P.toCamera([1.5, -2, 0.5], [10, 3, 4], P.cameraBasis(90, 0)), [5, -3.5, 8.5]), [5, -3.5, 8.5]);
  t.expect("um olho com coordenadas negativas: toCamera([0, 0, 0], [-1, -2, -3], basis)", () => near(P.toCamera([0, 0, 0], [-1, -2, -3], basis), [1, 3, -2]), [1, 3, -2]);
});

test("A volta inteira, e por baixo", (t, P) => {
  t.expect("cameraBasis(-90, 0)", () => near(P.cameraBasis(-90, 0), { right: [0, 1, 0], up: [0, 0, 1], forward: [1, 0, 0] }), { right: [0, 1, 0], up: [0, 0, 1], forward: [1, 0, 0] });
  t.expect("abaixo do chão a câmera olha para cima: cameraBasis(210, -30)", () => near(P.cameraBasis(210, -30), { right: [-0.866025, 0.5, 0], up: [-0.25, -0.433013, 0.866025], forward: [0.433013, 0.75, 0.5] }), { right: [-0.866025, 0.5, 0], up: [-0.25, -0.433013, 0.866025], forward: [0.433013, 0.75, 0.5] });
  t.expect("cameraBasis(22.5, 0).right", () => near(P.cameraBasis(22.5, 0).right, [0.92388, -0.382683, 0]), [0.92388, -0.382683, 0]);
  t.expect("uma volta e mais 90°: cameraBasis(450, 0).right", () => near(P.cameraBasis(450, 0).right, [0, -1, 0]), [0, -1, 0]);
});

test("A esfera: oeste, sul e os dois ângulos juntos", (t, P) => {
  t.expect("90° oeste: sphere(-Math.PI / 2, 0)", () => near(P.sphere(-Math.PI / 2, 0), [0, -1, 0]), [0, -1, 0]);
  t.expect("30° sul: sphere(0, -Math.PI / 6)", () => near(P.sphere(0, -Math.PI / 6), [0.866025, 0, -0.5]), [0.866025, 0, -0.5]);
  t.expect("sphere(Math.PI / 3, Math.PI / 4)", () => near(P.sphere(Math.PI / 3, Math.PI / 4), [0.353553, 0.612372, 0.707107]), [0.353553, 0.612372, 0.707107]);
});
