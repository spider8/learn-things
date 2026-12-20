// Testes do layout em linha. Cada linha aparece com y, altura e linha de base, depois cada
// pedaço de texto no seu x; um elemento em linha mostra o retângulo que cobre. Três casas decimais.

test("Uma linha tem a altura do line-height", (t, P) => {
  t.expect("layoutInline: '<p>x'", () => lineBoxesIn(P, '<p>x'), ['y 16 h 18 baseline 30: "x"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 30px\">x'", () => lineBoxesIn(P, '<p style="line-height: 30px">x'), ['y 16 h 30 baseline 36: "x"@8']);
  t.expect("layoutInline: '<p style=\"font: 20px/1 Helvetica\">x'", () => lineBoxesIn(P, '<p style="font: 20px/1 Helvetica">x'), ['y 20 h 20 baseline 36.9: "x"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 1.5; font-size: 10px\">x'", () => lineBoxesIn(P, '<p style="line-height: 1.5; font-size: 10px">x'), ['y 10 h 15 baseline 21: "x"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 150%; font-size: 13px\">x'", () => lineBoxesIn(P, '<p style="line-height: 150%; font-size: 13px">x'), ['y 13 h 19.5 baseline 27: "x"@8']);
});

test("normal depende da fonte", (t, P) => {
  t.expect("layoutInline: '<p style=\"font-family: Helvetica\">x'", () => lineBoxesIn(P, '<p style="font-family: Helvetica">x'), ['y 16 h 18 baseline 30.32: "x"@8']);
  t.expect("layoutInline: '<p style=\"font-family: Georgia\">x'", () => lineBoxesIn(P, '<p style="font-family: Georgia">x'), ['y 16 h 19 baseline 31.082: "x"@8']);
  t.expect("layoutInline: '<p style=\"font-family: Verdana; font-size: 13px\">x'", () => lineBoxesIn(P, '<p style="font-family: Verdana; font-size: 13px">x'), ['y 13 h 16 baseline 26.17: "x"@8']);
  t.expect("layoutInline: '<p style=\"font-family: Menlo; font-size: 15px\">x'", () => lineBoxesIn(P, '<p style="font-family: Menlo; font-size: 15px">x'), ['y 15 h 18 baseline 29.193: "x"@8']);
});

test("Tamanhos diferentes dividem uma linha de base", (t, P) => {
  t.expect("layoutInline: '<p>a <span style=\"font-size: 32px\">b</span> c'", () => lineBoxesIn(P, '<p>a <span style="font-size: 32px">b</span> c'), ['y 16 h 37 baseline 45: "a "@8 "b"@19.102 " "@35.102 "c"@39.102', '  span 19.102,16 16×37']);
  t.expect("layoutInline: '<p style=\"line-height: 10px\">a <span style=\"font-size: 30px\">b</span>'", () => lineBoxesIn(P, '<p style="line-height: 10px">a <span style="font-size: 30px">b</span>'), ['y 16 h 15 baseline 31: "a "@8 "b"@19.102', '  span 19.102,3.5 15×35']);
  t.expect("layoutInline: '<p><span style=\"font-size: 8px\">a</span> <span style=\"font: 20px Helvetica\">b</span>'", () => lineBoxesIn(P, '<p><span style="font-size: 8px">a</span> <span style="font: 20px Helvetica">b</span>'), ['y 16 h 23 baseline 34.4: "a"@8 " "@11.551 "b"@15.551', '  span 8,27.4 3.551×9', '  span 15.551,16 11.123×23']);
  t.expect("layoutInline: '<p style=\"font-size: 24px\"><span style=\"font-size: 10px\">small</span></p>'", () => lineBoxesIn(P, '<p style="font-size: 24px"><span style="font-size: 10px">small</span></p>'), ['y 24 h 28 baseline 46: "small"@8', '  span 8,36.5 21.665×12']);
});

test("As linhas se empilham dentro do bloco", (t, P) => {
  t.expect("layoutInline: '<div style=\"width: 60px; font-size: 13px\">one two three four five</div>'", () => lineBoxesIn(P, '<div style="width: 60px; font-size: 13px">one two three four five</div>'), ['y 8 h 15 baseline 19.75: "one "@8 "two"@30.02', 'y 23 h 15 baseline 34.75: "three "@8 "four"@37.231', 'y 38 h 15 baseline 49.75: "five"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 1.15\">a<br>b<br>c'", () => lineBoxesIn(P, '<p style="line-height: 1.15">a<br>b<br>c'), ['y 16 h 18.391 baseline 30.195: "a"@8', 'y 34.391 h 18.391 baseline 48.586: "b"@8', 'y 52.781 h 18.391 baseline 66.977: "c"@8']);
  t.expect("layoutInline: '<p style=\"font-size: 15px\">a<br>b'", () => lineBoxesIn(P, '<p style="font-size: 15px">a<br>b'), ['y 15 h 17 baseline 28.25: "a"@8', 'y 32 h 17 baseline 45.25: "b"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 1.3\">a <span style=\"font: 21px Georgia\">b</span><br>c <span style=\"font: 21px Georgia\">d</span><br>e <span style=\"font: 21px Georgia\">f</span>'", () => lineBoxesIn(P, '<p style="line-height: 1.3">a <span style="font: 21px Georgia">b</span><br>c <span style="font: 21px Georgia">d</span><br>e <span style="font: 21px Georgia">f</span>'), ['y 16 h 24.725 baseline 35.326: "a "@8 "b"@19.102', '  span 19.102,16.07 11.761×23.861', 'y 40.725 h 24.725 baseline 60.051: "c "@8 "d"@19.102', '  span 19.102,40.794 12.059×23.861', 'y 65.45 h 24.725 baseline 84.776: "e "@8 "f"@19.102', '  span 19.102,65.519 6.829×23.861']);
});

test("text-align", (t, P) => {
  t.expect("layoutInline: '<p style=\"text-align: center\">x'", () => lineBoxesIn(P, '<p style="text-align: center">x'), ['y 16 h 18 baseline 30: "x"@396']);
  t.expect("layoutInline: '<p style=\"text-align: right\">a b'", () => lineBoxesIn(P, '<p style="text-align: right">a b'), ['y 16 h 18 baseline 30: "a "@772.898 "b"@784']);
  t.expect("layoutInline: '<div style=\"width: 100px; text-align: center\">a long line of words</div>'", () => lineBoxesIn(P, '<div style="width: 100px; text-align: center">a long line of words</div>'), ['y 8 h 18 baseline 22: "a "@15.563 "long "@26.664 "line "@59.109 "of"@87.102', 'y 26 h 18 baseline 40: "words"@38.438']);
  t.expect("layoutInline: '<div style=\"width: 20px; text-align: right\">overflowing</div>'", () => lineBoxesIn(P, '<div style="width: 20px; text-align: right">overflowing</div>'), ['y 8 h 18 baseline 22: "overflowing"@8']);
});

test("Caixas em linha cobrem o texto delas", (t, P) => {
  t.expect("layoutInline: '<p>a <b>bold words</b> c'", () => lineBoxesIn(P, '<p>a <b>bold words</b> c'), ['y 16 h 18 baseline 30: "a "@8 "bold "@19.102 "words"@53.344 " "@95.125 "c"@99.125', '  b 19.102,16 76.023×18']);
  t.expect("layoutInline: '<p><span style=\"font-size: 20px\">x</span> y'", () => lineBoxesIn(P, '<p><span style="font-size: 20px">x</span> y'), ['y 16 h 23 baseline 34: "x"@8 " "@18 "y"@22', '  span 8,16 10×23']);
  t.expect("layoutInline: '<div style=\"width: 60px\">a <i>one two three</i> b</div>'", () => lineBoxesIn(P, '<div style="width: 60px">a <i>one two three</i> b</div>'), ['y 8 h 18 baseline 22: "a "@8 "one"@19.102', '  i 19.102,8 23.102×18', 'y 26 h 18 baseline 40: "two "@8 "three"@35.117', '  i 8,26 59.406×18', 'y 44 h 18 baseline 58: "b"@8']);
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkWebKit(t, P, (pages, n) => `os ${n} trechos de texto e caixas em linha das ${pages} páginas batem com o WebKit`, undefined, ["texts","inlines"]);
});
