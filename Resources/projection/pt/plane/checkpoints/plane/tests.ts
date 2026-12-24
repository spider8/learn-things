// Testes do checkpoint plane. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Um painel do mesmo tamanho não muda nada", (t, P) => {
  t.expect("toPanel([100, 50], VIEW, { width: 640, height: 400 })", () => near(P.toPanel([100, 50], VIEW, { width: 640, height: 400 }), [100, 50]), [100, 50]);
  t.expect("toDrawing([100, 50], VIEW, { width: 640, height: 400 })", () => near(P.toDrawing([100, 50], VIEW, { width: 640, height: 400 }), [100, 50]), [100, 50]);
});

test("Um painel com o dobro do tamanho: só a escala", (t, P) => {
  t.expect("toPanel([100, 50], VIEW, { width: 1280, height: 800 })", () => near(P.toPanel([100, 50], VIEW, { width: 1280, height: 800 }), [200, 100]), [200, 100]);
  t.expect("toPanel([640, 400], VIEW, { width: 1280, height: 800 })", () => near(P.toPanel([640, 400], VIEW, { width: 1280, height: 800 }), [1280, 800]), [1280, 800]);
});

test("Um painel largo deixa uma margem de cada lado", (t, P) => {
  t.expect("escala 1, sobram 360, 180 de cada lado: toPanel([0, 0], VIEW, { width: 1000, height: 400 })", () => near(P.toPanel([0, 0], VIEW, { width: 1000, height: 400 }), [180, 0]), [180, 0]);
  t.expect("toPanel([320, 200], VIEW, { width: 1000, height: 400 })", () => near(P.toPanel([320, 200], VIEW, { width: 1000, height: 400 }), [500, 200]), [500, 200]);
  t.expect("toPanel([640, 400], VIEW, { width: 1000, height: 400 })", () => near(P.toPanel([640, 400], VIEW, { width: 1000, height: 400 }), [820, 400]), [820, 400]);
});

test("Um painel alto deixa uma margem em cima e embaixo", (t, P) => {
  t.expect("escala 0,5, sobram 400, 200 em cima: toPanel([0, 0], VIEW, { width: 320, height: 600 })", () => near(P.toPanel([0, 0], VIEW, { width: 320, height: 600 }), [0, 200]), [0, 200]);
  t.expect("toPanel([100, 100], VIEW, { width: 320, height: 600 })", () => near(P.toPanel([100, 100], VIEW, { width: 320, height: 600 }), [50, 250]), [50, 250]);
  t.expect("toPanel([640, 400], VIEW, { width: 320, height: 600 })", () => near(P.toPanel([640, 400], VIEW, { width: 320, height: 600 }), [320, 400]), [320, 400]);
});

test("Do painel de volta ao desenho", (t, P) => {
  t.expect("toDrawing([500, 200], VIEW, { width: 1000, height: 400 })", () => near(P.toDrawing([500, 200], VIEW, { width: 1000, height: 400 }), [320, 200]), [320, 200]);
  t.expect("toDrawing([50, 250], VIEW, { width: 320, height: 600 })", () => near(P.toDrawing([50, 250], VIEW, { width: 320, height: 600 }), [100, 100]), [100, 100]);
  t.expect("um clique na margem cai fora do desenho: toDrawing([90, 200], VIEW, { width: 1000, height: 400 })", () => near(P.toDrawing([90, 200], VIEW, { width: 1000, height: 400 }), [-90, 200]), [-90, 200]);
});

test("Ida e volta chega ao mesmo ponto", (t, P) => {
  t.do("const panel = { width: 900, height: 700 }", () => {});
  const panel = { width: 900, height: 700 };
  t.expect("toDrawing(toPanel([123, 45], VIEW, panel), VIEW, panel)", () => near(P.toDrawing(P.toPanel([123, 45], VIEW, panel), VIEW, panel), [123, 45]), [123, 45]);
  t.expect("toPanel(toDrawing([450, 350], VIEW, panel), VIEW, panel)", () => near(P.toPanel(P.toDrawing([450, 350], VIEW, panel), VIEW, panel), [450, 350]), [450, 350]);
});

test("Outro viewBox", (t, P) => {
  t.do("const view = { width: 200, height: 100 }", () => {});
  const view = { width: 200, height: 100 };
  t.expect("escala 2, sobram 200 em cima e embaixo: toPanel([10, 10], view, { width: 400, height: 400 })", () => near(P.toPanel([10, 10], view, { width: 400, height: 400 }), [20, 120]), [20, 120]);
  t.expect("toDrawing([20, 120], view, { width: 400, height: 400 })", () => near(P.toDrawing([20, 120], view, { width: 400, height: 400 }), [10, 10]), [10, 10]);
});

test("Os pontos que recebe ficam como estavam", (t, P) => {
  t.do("const p = [100, 50], q = [500, 200]", () => {});
  const p = [100, 50], q = [500, 200];
  t.do("toPanel(p, VIEW, { width: 1000, height: 400 })", () => {});
  P.toPanel(p, VIEW, { width: 1000, height: 400 });
  t.do("toDrawing(q, VIEW, { width: 1000, height: 400 })", () => {});
  P.toDrawing(q, VIEW, { width: 1000, height: 400 });
  t.expect("o ponto depois de toPanel(p, …): p", () => near(p, [100, 50]), [100, 50]);
  t.expect("o ponto depois de toDrawing(q, …): q", () => near(q, [500, 200]), [500, 200]);
});
