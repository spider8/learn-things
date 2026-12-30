// Testes do checkpoint iso. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Só X: para a direita e para baixo", (t, P) => {
  t.expect("projectIso([40, 0, 0])", () => near(pictured(t, [40, 0, 0], P.projectIso([40, 0, 0])), [34.641016, 20]), [34.641016, 20]);
  t.expect("projectIso([1, 0, 0])", () => near(pictured(t, [1, 0, 0], P.projectIso([1, 0, 0])), [0.866025, 0.5]), [0.866025, 0.5]);
});

test("Só Y: para a esquerda e para baixo", (t, P) => {
  t.expect("projectIso([0, 40, 0])", () => near(pictured(t, [0, 40, 0], P.projectIso([0, 40, 0])), [-34.641016, 20]), [-34.641016, 20]);
});

test("X e Y juntos: os passos para os lados se cancelam", (t, P) => {
  t.expect("+34,64 − 34,64 para os lados, 20 + 20 para baixo: projectIso([40, 40, 0])", () => near(pictured(t, [40, 40, 0], P.projectIso([40, 40, 0])), [0, 40]), [0, 40]);
});

test("Z sobe e não mexe em u", (t, P) => {
  t.expect("projectIso([0, 0, 10])", () => near(pictured(t, [0, 0, 10], P.projectIso([0, 0, 10])), [0, -10]), [0, -10]);
  t.expect("projectIso([40, 40, 15])", () => near(pictured(t, [40, 40, 15], P.projectIso([40, 40, 15])), [0, 25]), [0, 25]);
  t.expect("mais Z, o mesmo u: projectIso([40, 40, 60])", () => near(pictured(t, [40, 40, 60], P.projectIso([40, 40, 60])), [0, -20]), [0, -20]);
});

test("Os três de uma vez", (t, P) => {
  t.expect("projectIso([10, 2, 5])", () => near(pictured(t, [10, 2, 5], P.projectIso([10, 2, 5])), [6.928203, 1]), [6.928203, 1]);
  t.expect("projectIso([-2, 0, -5])", () => near(pictured(t, [-2, 0, -5], P.projectIso([-2, 0, -5])), [-1.732051, 4]), [-1.732051, 4]);
});

test("Origem e escala, uma de cada vez", (t, P) => {
  t.expect("sem centro, escala 1, origem 0: igual a projectIso: isoToScreen([40, 40, 15], [0, 0, 0], 1, [0, 0])", () => near(P.isoToScreen([40, 40, 15], [0, 0, 0], 1, [0, 0]), [0, 25]), [0, 25]);
  t.expect("a origem desloca o resultado: isoToScreen([40, 40, 15], [0, 0, 0], 1, [320, 110])", () => near(P.isoToScreen([40, 40, 15], [0, 0, 0], 1, [320, 110]), [320, 135]), [320, 135]);
  t.expect("a escala estica a distância até a origem: isoToScreen([40, 40, 15], [0, 0, 0], 4, [320, 110])", () => near(P.isoToScreen([40, 40, 15], [0, 0, 0], 4, [320, 110]), [320, 210]), [320, 210]);
  t.expect("a escala nunca desloca a origem: isoToScreen([0, 0, 0], [0, 0, 0], 7, [320, 110])", () => near(P.isoToScreen([0, 0, 0], [0, 0, 0], 7, [320, 110]), [320, 110]), [320, 110]);
});

test("O centro sai antes da projeção", (t, P) => {
  t.expect("o centro cai na origem: isoToScreen([40, 40, 0], [40, 40, 0], 4, [320, 110])", () => near(P.isoToScreen([40, 40, 0], [40, 40, 0], 4, [320, 110]), [320, 110]), [320, 110]);
  t.expect("isoToScreen([50, 40, 0], [40, 40, 0], 4, [320, 110])", () => near(P.isoToScreen([50, 40, 0], [40, 40, 0], 4, [320, 110]), [354.641016, 130]), [354.641016, 130]);
  t.expect("isoToScreen([10, 0, 0], [0, 10, 0], 2, [0, 0])", () => near(P.isoToScreen([10, 0, 0], [0, 10, 0], 2, [0, 0]), [34.641016, 0]), [34.641016, 0]);
  t.expect("o centro também tem altura: 10 acima dele, vezes 4: isoToScreen([40, 40, 15], [40, 40, 5], 4, [320, 110])", () => near(P.isoToScreen([40, 40, 15], [40, 40, 5], 4, [320, 110]), [320, 70]), [320, 70]);
});

test("Frações e negativos", (t, P) => {
  t.expect("projectIso([0.5, 0.25, 0.1])", () => near(pictured(t, [0.5, 0.25, 0.1], P.projectIso([0.5, 0.25, 0.1])), [0.216506, 0.275]), [0.216506, 0.275]);
  t.expect("o ponto menos o centro é (−2, 4, 0,75): isoToScreen([-1.5, 2.5, 0.5], [0.5, -1.5, -0.25], 0.5, [-10.5, 0.25])", () => near(P.isoToScreen([-1.5, 2.5, 0.5], [0.5, -1.5, -0.25], 0.5, [-10.5, 0.25]), [-13.098076, 0.375]), [-13.098076, 0.375]);
});

test("O ponto e o centro ficam onde estavam", (t, P) => {
  t.do("const point = [50, 40, 0], center = [40, 40, 0]", () => {});
  const point = [50, 40, 0], center = [40, 40, 0];
  t.expect("isoToScreen(point, center, 4, [320, 110])", () => near(P.isoToScreen(point, center, 4, [320, 110]), [354.641016, 130]), [354.641016, 130]);
  t.expect("as duas listas depois da chamada: [point, center]", () => near([point, center], [[50, 40, 0], [40, 40, 0]]), [[50, 40, 0], [40, 40, 0]]);
});
