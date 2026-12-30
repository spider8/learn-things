// Testes do checkpoint box. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Oito cantos: a base e a base erguida", (t, P) => {
  t.expect("box(2, 3, 5).vertices", () => near(P.box(2, 3, 5).vertices, [[0, 0, 0], [2, 0, 0], [2, 3, 0], [0, 3, 0], [0, 0, 5], [2, 0, 5], [2, 3, 5], [0, 3, 5]]), [[0, 0, 0], [2, 0, 0], [2, 3, 0], [0, 3, 0], [0, 0, 5], [2, 0, 5], [2, 3, 5], [0, 3, 5]]);
});

test("Altura zero: tampo e base coincidem", (t, P) => {
  t.do("const flat = box(4, 4, 0).vertices", () => {});
  const flat = P.box(4, 4, 0).vertices;
  t.expect("flat.slice(4)", () => near(flat.slice(4), [[0, 0, 0], [4, 0, 0], [4, 4, 0], [0, 4, 0]]), [[0, 0, 0], [4, 0, 0], [4, 4, 0], [0, 4, 0]]);
  t.expect("os oito cantos continuam lá: flat.length", () => near(flat.length, 8), 8);
  t.expect("e as seis faces também: box(4, 4, 0).faces.length", () => near(P.box(4, 4, 0).faces.length, 6), 6);
});

test("Erguer muda z e mais nada", (t, P) => {
  t.do("const corners = box(2, 3, 5).vertices", () => {});
  const corners = P.box(2, 3, 5).vertices;
  t.expect("[0, 1, 2, 3].map(i => subtract(corners[i + 4] ?? [], corners[i] ?? []))", () => near([0, 1, 2, 3].map(i => P.subtract(corners[i + 4] ?? [], corners[i] ?? [])), [[0, 0, 5], [0, 0, 5], [0, 0, 5], [0, 0, 5]]), [[0, 0, 5], [0, 0, 5], [0, 0, 5], [0, 0, 5]]);
});

test("A base e o tampo", (t, P) => {
  t.expect("vista por baixo, a base anda ao contrário: box(2, 3, 5).faces[0]", () => near(P.box(2, 3, 5).faces[0], [0, 3, 2, 1]), [0, 3, 2, 1]);
  t.expect("box(2, 3, 5).faces[1]", () => near(P.box(2, 3, 5).faces[1], [4, 5, 6, 7]), [4, 5, 6, 7]);
});

test("As quatro paredes", (t, P) => {
  t.expect("box(2, 3, 5).faces.slice(2)", () => near(P.box(2, 3, 5).faces.slice(2), [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]), [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]);
});

test("Cada canto pertence a três faces", (t, P) => {
  t.do("const shape = box(1, 1, 1)", () => {});
  const shape = P.box(1, 1, 1);
  t.expect("shape.faces.length", () => near(shape.faces.length, 6), 6);
  t.expect("[0, 1, 2, 3, 4, 5, 6, 7].map(corner => shape.faces.filter(face => face.includes(corner)).length)", () => near([0, 1, 2, 3, 4, 5, 6, 7].map(corner => shape.faces.filter(face => face.includes(corner)).length), [3, 3, 3, 3, 3, 3, 3, 3]), [3, 3, 3, 3, 3, 3, 3, 3]);
});

test("Toda face olha para fora", (t, P) => {
  t.do("const shape = box(2, 3, 5), middle = [1, 1.5, 2.5]", () => {});
  const shape = P.box(2, 3, 5), middle = [1, 1.5, 2.5];
  const outward = face => { const [a, b, c] = face.map(i => shape.vertices[i]); return P.dot(P.faceNormal(a, b, c), P.subtract(a, middle)) > 0; };
  t.expect("a normal de cada face aponta para longe do meio: shape.faces.map(outward)", () => near(shape.faces.map(outward), [true, true, true, true, true, true]), [true, true, true, true, true, true]);
});

test("Tamanhos com fração", (t, P) => {
  t.expect("box(0.5, 1.5, 2.5).vertices.slice(1, 3)", () => near(P.box(0.5, 1.5, 2.5).vertices.slice(1, 3), [[0.5, 0, 0], [0.5, 1.5, 0]]), [[0.5, 0, 0], [0.5, 1.5, 0]]);
  t.expect("o canto oposto à origem: box(0.5, 1.5, 2.5).vertices[6]", () => near(P.box(0.5, 1.5, 2.5).vertices[6], [0.5, 1.5, 2.5]), [0.5, 1.5, 2.5]);
});
