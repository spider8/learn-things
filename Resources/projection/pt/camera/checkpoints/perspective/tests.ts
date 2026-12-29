// Testes do checkpoint perspective. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("A distância focal", (t, P) => {
  t.expect("campo de 90°: tan 45° é 1: focalLength(400, Math.PI / 2)", () => near(P.focalLength(400, Math.PI / 2), 200), 200);
  t.expect("focalLength(400, Math.PI / 3)", () => near(P.focalLength(400, Math.PI / 3), 346.410162), 346.410162);
  t.expect("focalLength(800, Math.PI / 2)", () => near(P.focalLength(800, Math.PI / 2), 400), 400);
});

test("Campo mais estreito, distância focal maior", (t, P) => {
  t.expect("focalLength(400, Math.PI / 6)", () => near(P.focalLength(400, Math.PI / 6), 746.410162), 746.410162);
  t.expect("o campo de visão chega em radianos: focalLength(400, radians(90))", () => near(P.focalLength(400, P.radians(90)), 200), 200);
});

test("Ortográfica: a profundidade fica de fora", (t, P) => {
  t.expect("projectOrtho([10, 5, 100], 2, [320, 200])", () => near(P.projectOrtho([10, 5, 100], 2, [320, 200]), [340, 190]), [340, 190]);
  t.expect("nove vezes mais longe, o mesmo lugar: projectOrtho([10, 5, 900], 2, [320, 200])", () => near(P.projectOrtho([10, 5, 900], 2, [320, 200]), [340, 190]), [340, 190]);
});

test("O Y da câmera sobe, o V da tela desce", (t, P) => {
  t.expect("projectOrtho([0, 10, 50], 1, [320, 200])", () => near(P.projectOrtho([0, 10, 50], 1, [320, 200]), [320, 190]), [320, 190]);
  t.expect("projectPerspective([0, 10, 100], 200, [320, 200])", () => near(P.projectPerspective([0, 10, 100], 200, [320, 200]), [320, 180]), [320, 180]);
});

test("Perspectiva: dividir pela profundidade", (t, P) => {
  t.expect("200 × 10 / 100: projectPerspective([10, 0, 100], 200, [320, 200])", () => near(P.projectPerspective([10, 0, 100], 200, [320, 200]), [340, 200]), [340, 200]);
  t.expect("o dobro da profundidade, metade do afastamento: projectPerspective([10, 0, 200], 200, [320, 200])", () => near(P.projectPerspective([10, 0, 200], 200, [320, 200]), [330, 200]), [330, 200]);
});

test("No plano de imagem nada muda de tamanho", (t, P) => {
  t.expect("profundidade igual à distância focal: projectPerspective([30, -40, 200], 200, [0, 0])", () => near(P.projectPerspective([30, -40, 200], 200, [0, 0]), [30, 40]), [30, 40]);
  t.expect("no eixo da câmera: o centro: projectPerspective([0, 0, 37], 123, [320, 200])", () => near(P.projectPerspective([0, 0, 37], 123, [320, 200]), [320, 200]), [320, 200]);
});

test("Do campo de visão à tela", (t, P) => {
  t.do("const focal = focalLength(400, radians(90))", () => {});
  const focal = P.focalLength(400, P.radians(90));
  t.expect("projectPerspective([100, 0, 400], focal, [320, 200])", () => near(P.projectPerspective([100, 0, 400], focal, [320, 200]), [370, 200]), [370, 200]);
  t.expect("projectPerspective([100, 200, 400], focal, [320, 200])", () => near(P.projectPerspective([100, 200, 400], focal, [320, 200]), [370, 100]), [370, 100]);
});

test("Frações e negativos", (t, P) => {
  t.expect("focalLength(401, Math.PI / 2)", () => near(P.focalLength(401, Math.PI / 2), 200.5), 200.5);
  t.expect("projectOrtho([-10, -5.5, 100], 0.5, [-3.5, 0.25])", () => near(P.projectOrtho([-10, -5.5, 100], 0.5, [-3.5, 0.25]), [-8.5, 3]), [-8.5, 3]);
  t.expect("100,5 × 0,5 / 2 é 25,125: projectPerspective([-0.5, 0.25, 2], 100.5, [10.5, -4])", () => near(P.projectPerspective([-0.5, 0.25, 2], 100.5, [10.5, -4]), [-14.625, -16.5625]), [-14.625, -16.5625]);
  t.expect("profundidade abaixo de 1 aumenta: projectPerspective([1, 0, 0.5], 600, [0, 0])", () => near(P.projectPerspective([1, 0, 0.5], 600, [0, 0]), [1200, 0]), [1200, 0]);
});
