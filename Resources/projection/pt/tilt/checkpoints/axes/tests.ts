// Testes do checkpoint axes. Gerado por tools/projection/tests.mjs a partir de cases.mjs:
// mude lá. near() compara números com tolerância de 0,000001.

test("Graus em radianos", (t, P) => {
  t.expect("meia volta é π: radians(180)", () => near(P.radians(180), 3.141593), 3.141593);
  t.expect("radians(90)", () => near(P.radians(90), 1.570796), 1.570796);
  t.expect("radians(30)", () => near(P.radians(30), 0.523599), 0.523599);
});

test("Zero, uma volta inteira e para trás", (t, P) => {
  t.expect("radians(0)", () => near(P.radians(0), 0), 0);
  t.expect("radians(360)", () => near(P.radians(360), 6.283185), 6.283185);
  t.expect("radians(-90)", () => near(P.radians(-90), -1.570796), -1.570796);
});

test("O eixo X do desenho, a 30°", (t, P) => {
  t.expect("√3/2 para o lado, ½ para baixo: direction(30)", () => near(P.direction(30), [0.866025, 0.5]), [0.866025, 0.5]);
});

test("O eixo Y do desenho, a 150°", (t, P) => {
  t.expect("direction(150)", () => near(P.direction(150), [-0.866025, 0.5]), [-0.866025, 0.5]);
});

test("O eixo Z aponta para cima", (t, P) => {
  t.expect("direction(-90)", () => near(P.direction(-90), [0, -1]), [0, -1]);
  t.expect("120° depois de 150°: direction(270)", () => near(P.direction(270), [0, -1]), [0, -1]);
});

test("Para o lado e para baixo", (t, P) => {
  t.expect("direction(0)", () => near(P.direction(0), [1, 0]), [1, 0]);
  t.expect("na tela, 90° aponta para baixo: direction(90)", () => near(P.direction(90), [0, 1]), [0, 1]);
  t.expect("direction(180)", () => near(P.direction(180), [-1, 0]), [-1, 0]);
});

test("Todo passo tem comprimento 1", (t, P) => {
  t.expect("direction(45)", () => near(P.direction(45), [0.707107, 0.707107]), [0.707107, 0.707107]);
  t.expect("lengthOf(direction(73))", () => near(P.lengthOf(P.direction(73)), 1), 1);
  t.expect("lengthOf(direction(200))", () => near(P.lengthOf(P.direction(200)), 1), 1);
});

test("Qualquer ângulo, não só os inteiros", (t, P) => {
  t.expect("radians(22.5)", () => near(P.radians(22.5), 0.392699), 0.392699);
  t.expect("radians(1)", () => near(P.radians(1), 0.017453), 0.017453);
  t.expect("duas voltas são 4π: radians(720)", () => near(P.radians(720), 12.566371), 12.566371);
  t.expect("direction(22.5)", () => near(P.direction(22.5), [0.92388, 0.382683]), [0.92388, 0.382683]);
  t.expect("uma volta e mais 45°: direction(405)", () => near(P.direction(405), [0.707107, 0.707107]), [0.707107, 0.707107]);
});
