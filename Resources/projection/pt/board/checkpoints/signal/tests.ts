// Testes do checkpoint signal. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("O comprimento da rota", (t, P) => {
  t.expect("pathLength([[0, 0, 0], [30, 0, 0], [30, 40, 0]])", () => near(P.pathLength([[0, 0, 0], [30, 0, 0], [30, 40, 0]]), 70), 70);
  t.expect("medido no mundo, em três dimensões: pathLength([[0, 0, 0], [2, 3, 6]])", () => near(P.pathLength([[0, 0, 0], [2, 3, 6]]), 7), 7);
  t.expect("pathLength([[5, 5, 5]])", () => near(P.pathLength([[5, 5, 5]]), 0), 0);
});

test("A distância escolhe o trecho", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("pointAt(route, 15)", () => near(P.pointAt(route, 15), [15, 0, 0]), [15, 0, 0]);
  t.expect("exatamente na esquina: pointAt(route, 30)", () => near(P.pointAt(route, 30), [30, 0, 0]), [30, 0, 0]);
  t.expect("30 no primeiro trecho, 20 no segundo: pointAt(route, 50)", () => near(P.pointAt(route, 50), [30, 20, 0]), [30, 20, 0]);
});

test("Antes do começo e depois do fim", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("pointAt(route, 70)", () => near(P.pointAt(route, 70), [30, 40, 0]), [30, 40, 0]);
  t.expect("pointAt(route, 999)", () => near(P.pointAt(route, 999), [30, 40, 0]), [30, 40, 0]);
  t.expect("pointAt(route, -5)", () => near(P.pointAt(route, -5), [0, 0, 0]), [0, 0, 0]);
});

test("Uma rota no alto, longe da origem", (t, P) => {
  t.do("const route = [[5, 5, 10], [5, 5, 30]]", () => {});
  const route = [[5, 5, 10], [5, 5, 30]];
  t.expect("um quarto da subida: pointAt(route, 5)", () => near(P.pointAt(route, 5), [5, 5, 15]), [5, 5, 15]);
  t.expect("o primeiro ponto da rota, não o do mundo: pointAt(route, -5)", () => near(P.pointAt(route, -5), [5, 5, 10]), [5, 5, 10]);
});

test("Velocidade constante, também na esquina", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("signal(route, 10, 1.5).position", () => near(P.signal(route, 10, 1.5).position, [15, 0, 0]), [15, 0, 0]);
  t.expect("signal(route, 10, 2.5).position", () => near(P.signal(route, 10, 2.5).position, [25, 0, 0]), [25, 0, 0]);
  t.expect("um segundo a mais, dez unidades a mais: signal(route, 10, 3.5).position", () => near(P.signal(route, 10, 3.5).position, [30, 5, 0]), [30, 5, 0]);
});

test("A chegada acende o destino", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("signal(route, 10, 6.9).lit", () => near(P.signal(route, 10, 6.9).lit, 0), 0);
  t.expect("70 unidades a 10 por segundo: signal(route, 10, 7)", () => near(P.signal(route, 10, 7), { position: [30, 40, 0], lit: 1 }), { position: [30, 40, 0], lit: 1 });
});

test("A volta, e de novo", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("signal(route, 10, 9)", () => near(P.signal(route, 10, 9), { position: [30, 20, 0], lit: 1 }), { position: [30, 20, 0], lit: 1 });
  t.expect("de volta ao começo, que acende por sua vez: signal(route, 10, 14)", () => near(P.signal(route, 10, 14), { position: [0, 0, 0], lit: 0 }), { position: [0, 0, 0], lit: 0 });
  t.expect("signal(route, 10, 15.5).position", () => near(P.signal(route, 10, 15.5).position, [15, 0, 0]), [15, 0, 0]);
  t.expect("duas idas e voltas completas são 28 s: signal(route, 10, 29.5)", () => near(P.signal(route, 10, 29.5), { position: [15, 0, 0], lit: 0 }), { position: [15, 0, 0], lit: 0 });
});

test("Segundos negativos valem como zero", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("signal(route, 10, -3)", () => near(P.signal(route, 10, -3), { position: [0, 0, 0], lit: 0 }), { position: [0, 0, 0], lit: 0 });
  t.expect("signal(route, 10, -9)", () => near(P.signal(route, 10, -9), { position: [0, 0, 0], lit: 0 }), { position: [0, 0, 0], lit: 0 });
  t.expect("outra rota: o primeiro ponto dela: signal([[5, 5, 10], [5, 5, 30]], 10, -3)", () => near(P.signal([[5, 5, 10], [5, 5, 30]], 10, -3), { position: [5, 5, 10], lit: 0 }), { position: [5, 5, 10], lit: 0 });
});

test("O mesmo segundo, a mesma resposta", (t, P) => {
  t.do("const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]", () => {});
  const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];
  t.expect("signal(route, 10, 9).position", () => near(P.signal(route, 10, 9).position, [30, 20, 0]), [30, 20, 0]);
  t.expect("um segundo anterior, pedido depois: signal(route, 10, 3).position", () => near(P.signal(route, 10, 3).position, [30, 0, 0]), [30, 0, 0]);
  t.expect("signal(route, 10, 9).position", () => near(P.signal(route, 10, 9).position, [30, 20, 0]), [30, 20, 0]);
});

test("Rotas que dividiriam por zero", (t, P) => {
  t.expect("um trecho de comprimento zero: pointAt([[0, 0, 0], [0, 0, 0], [10, 0, 0]], 5)", () => near(P.pointAt([[0, 0, 0], [0, 0, 0], [10, 0, 0]], 5), [5, 0, 0]), [5, 0, 0]);
  t.expect("pointAt([[0, 0, 0], [0, 0, 0], [10, 0, 0]], 0)", () => near(P.pointAt([[0, 0, 0], [0, 0, 0], [10, 0, 0]], 0), [0, 0, 0]), [0, 0, 0]);
  t.expect("uma rota de um ponto só: signal([[1, 2, 3]], 10, 4)", () => near(P.signal([[1, 2, 3]], 10, 4), { position: [1, 2, 3], lit: 0 }), { position: [1, 2, 3], lit: 0 });
});

test("Trechos curtos e coordenadas negativas", (t, P) => {
  t.expect("pathLength([[0, 0, 0], [0.5, 0, 0], [0.5, 0.25, 0]])", () => near(P.pathLength([[0, 0, 0], [0.5, 0, 0], [0.5, 0.25, 0]]), 0.75), 0.75);
  t.expect("dentro de um trecho menor que 1: pointAt([[0, 0, 0], [0.5, 0, 0], [0.5, 10, 0]], 0.25)", () => near(P.pointAt([[0, 0, 0], [0.5, 0, 0], [0.5, 10, 0]], 0.25), [0.25, 0, 0]), [0.25, 0, 0]);
  t.expect("pointAt([[-10, 0, 0], [10, 0, 0]], 5)", () => near(P.pointAt([[-10, 0, 0], [10, 0, 0]], 5), [-5, 0, 0]), [-5, 0, 0]);
  t.expect("2,5 por segundo durante 2 s: signal([[-10, 0, 0], [10, 0, 0]], 2.5, 2)", () => near(P.signal([[-10, 0, 0], [10, 0, 0]], 2.5, 2), { position: [-5, 0, 0], lit: 0 }), { position: [-5, 0, 0], lit: 0 });
});

test("Uma rota que termina onde começou", (t, P) => {
  t.do("const loop = [[0, 0, 0], [10, 0, 0], [10, 10, 0], [0, 10, 0], [0, 0, 0]]", () => {});
  const loop = [[0, 0, 0], [10, 0, 0], [10, 10, 0], [0, 10, 0], [0, 0, 0]];
  t.expect("pathLength(loop)", () => near(P.pathLength(loop), 40), 40);
  t.expect("no meio do último trecho: pointAt(loop, 35)", () => near(P.pointAt(loop, 35), [0, 5, 0]), [0, 5, 0]);
  t.expect("signal(loop, 10, 3.5)", () => near(P.signal(loop, 10, 3.5), { position: [0, 5, 0], lit: 0 }), { position: [0, 5, 0], lit: 0 });
  t.expect("5 depois do fim, já na volta: signal(loop, 10, 4.5)", () => near(P.signal(loop, 10, 4.5), { position: [0, 5, 0], lit: 1 }), { position: [0, 5, 0], lit: 1 });
});
