// Testes do layout em linha. Cada linha aparece com y, altura e linha de base, depois cada
// pedaço de texto no seu x; um elemento em linha mostra o retângulo que cobre. Três casas decimais.

test("Uma linha tem a altura do line-height", (t, P) => {
  t.expect("layoutInline: '<p>x'", () => lineBoxesIn(P, '<p>x'), ['y 16 h 18 baseline 30: "x"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 30px\">x'", () => lineBoxesIn(P, '<p style="line-height: 30px">x'), ['y 16 h 30 baseline 36: "x"@8']);
  t.expect("layoutInline: '<p style=\"font: 20px/1 Helvetica\">x'", () => lineBoxesIn(P, '<p style="font: 20px/1 Helvetica">x'), ['y 20 h 20 baseline 36.9: "x"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 1.5; font-size: 10px\">x'", () => lineBoxesIn(P, '<p style="line-height: 1.5; font-size: 10px">x'), ['y 10 h 15 baseline 21: "x"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 150%; font-size: 13px\">x'", () => lineBoxesIn(P, '<p style="line-height: 150%; font-size: 13px">x'), ['y 13 h 19.5 baseline 27: "x"@8']);
  t.expect("layoutInline: '<p>a\\u00a0'", () => lineBoxesIn(P, '<p>a\u00a0'), ['y 16 h 18 baseline 30: "a\u00a0"@8']);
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
  t.expect("layoutInline: '<p>a<br><br>b'", () => lineBoxesIn(P, '<p>a<br><br>b'), ['y 16 h 18 baseline 30: "a"@8', 'y 34 h 18 baseline 48: ', 'y 52 h 18 baseline 66: "b"@8']);
  t.expect("layoutInline: '<p style=\"line-height: 1.3\">a <span style=\"font: 21px Georgia\">b</span><br>c <span style=\"font: 21px Georgia\">d</span><br>e <span style=\"font: 21px Georgia\">f</span>'", () => lineBoxesIn(P, '<p style="line-height: 1.3">a <span style="font: 21px Georgia">b</span><br>c <span style="font: 21px Georgia">d</span><br>e <span style="font: 21px Georgia">f</span>'), ['y 16 h 24.725 baseline 35.326: "a "@8 "b"@19.102', '  span 19.102,16.07 11.761×23.861', 'y 40.725 h 24.725 baseline 60.051: "c "@8 "d"@19.102', '  span 19.102,40.794 12.059×23.861', 'y 65.45 h 24.725 baseline 84.776: "e "@8 "f"@19.102', '  span 19.102,65.519 6.829×23.861']);
});

test("As alturas são floats de 32 bits, e o total é cortado a 1/64", (t, P) => {
  t.expect("layoutInline, depois os blocos: '<p style=\"font: 13.3px Helvetica\">a<br>b<br>c'", () => blocksIn(P, '<p style="font: 13.3px Helvetica">a<br>b<br>c'), ['html 0,0 800×71.578', 'body 8,13.297 784×44.984', 'p 8,13.297 784×44.984']);
  t.expect("layoutInline, depois os blocos: '<p style=\"line-height: 29.8px\">a<br>b<br>c<br>d<br>e'", () => blocksIn(P, '<p style="line-height: 29.8px">a<br>b<br>c<br>d<br>e'), ['html 0,0 800×181', 'body 8,16 784×149', 'p 8,16 784×149']);
  t.expect("layoutInline, depois os blocos: '<p style=\"font-size: 22.6px\">a <span style=\"font-size: 22.8px\">b</span><br>a <span style=\"font-size: 22.8px\">b</span><br>a <span style=\"font-size: 22.8px\">b</span><br>a <span style=\"font-size: 22.8px\">b</span><br>a <span style=\"font-size: 22.8px\">b</span>'", () => blocksIn(P, '<p style="font-size: 22.6px">a <span style="font-size: 22.8px">b</span><br>a <span style="font-size: 22.8px">b</span><br>a <span style="font-size: 22.8px">b</span><br>a <span style="font-size: 22.8px">b</span><br>a <span style="font-size: 22.8px">b</span>'), ['html 0,0 800×175.438', 'body 8,22.594 784×130.25', 'p 8,22.594 784×130.25']);
  t.expect("layoutInline, depois os blocos: '<p style=\"font-size: 13.3px; line-height: 1.45\">a<br>b<br>c'", () => blocksIn(P, '<p style="font-size: 13.3px; line-height: 1.45">a<br>b<br>c'), ['html 0,0 800×84.391', 'body 8,13.297 784×57.797', 'p 8,13.297 784×57.797']);
  t.expect("layoutInline, depois os blocos: '<p style=\"font: 13px/1.3 Times\">a <span style=\"font: 19px Times\">b</span><br>c <span style=\"font: 16px Times\">d</span>'", () => blocksIn(P, '<p style="font: 13px/1.3 Times">a <span style="font: 19px Times">b</span><br>c <span style="font: 16px Times">d</span>'), ['html 0,0 800×66.188', 'body 8,13 784×40.188', 'p 8,13 784×40.188']);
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
  t.expect("layoutInline: '<p>a <b><i>x</i> y</b> z'", () => lineBoxesIn(P, '<p>a <b><i>x</i> y</b> z'), ['y 16 h 18 baseline 30: "a "@8 "x"@19.102 " "@27.102 "y"@31.102 " "@39.102 "z"@43.102', '  b 19.102,16 20×18', '  i 19.102,16 8×18']);
  t.expect("layoutInline: '<div style=\"width: 50px\">TA <b>TA </b>TA</div>'", () => lineBoxesIn(P, '<div style="width: 50px">TA <b>TA </b>TA</div>'), ['y 8 h 18 baseline 22: "TA "@8 "TA"@31.18', '  b 31.18,8 20.172×18', 'y 26 h 18 baseline 40: "TA"@8']);
  t.expect("layoutInline: '<p><i><span style=\"font-size: 24px\">b</span> a</i>'", () => lineBoxesIn(P, '<p><i><span style="font-size: 24px">b</span> a</i>'), ['y 16 h 28 baseline 38: "b"@8 " "@20 "a"@24', '  i 8,24 24×18', '  span 8,16 12×28']);
  t.expect("layoutInline: '<div style=\"width: 50px\"><span style=\"font-size: 24px\">big words</span></div>'", () => lineBoxesIn(P, '<div style="width: 50px"><span style="font-size: 24px">big words</span></div>'), ['y 8 h 28 baseline 30: "big"@8', '  span 8,8 30.668×28', 'y 36 h 28 baseline 58: "words"@8', '  span 8,36 58.664×28']);
});

test("Cada pedaço de texto guarda a fonte, a cor e a linha de base dele", (t, P) => {
  t.expect("layoutInline, depois pintado: '<p>a <b style=\"color: red\">b</b> <span style=\"font: italic 20px Georgia\">c</span><br>d'", () => drawnIn(P, '<p>a <b style="color: red">b</b> <span style="font: italic 20px Georgia">c</span><br>d'), ['text "a " 8,33.978 16px Times rgb(0, 0, 0)', 'text "b" 19.102,33.978 700 16px Times rgb(255, 0, 0)', 'text " " 28,33.978 16px Times rgb(0, 0, 0)', 'text "c" 32,33.978 italic 20px Georgia rgb(0, 0, 0)', 'text "d" 8,52 16px Times rgb(0, 0, 0)']);
});

test("O retângulo de uma linha", (t, P) => {
  t.expect("layoutInline, o retângulo de cada linha: '<div style=\"width: 50px; padding-left: 10px\">one two three</div>'", () => lineRectsIn(P, '<div style="width: 50px; padding-left: 10px">one two three</div>'), ['18,8 23.102×18', '18,26 24×18', '18,44 31.977×18']);
  t.expect("layoutInline, o retângulo de cada linha: '<p style=\"text-align: right\">a b'", () => lineRectsIn(P, '<p style="text-align: right">a b'), ['772.898,16 19.102×18']);
  t.expect("layoutInline, o retângulo de cada linha: '<p style=\"text-align: center\">x<br>'", () => lineRectsIn(P, '<p style="text-align: center">x<br>'), ['396,16 8×18']);
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkWebKit(t, P, (pages, n) => `os ${n} trechos de texto e caixas em linha das ${pages} páginas batem com o WebKit`, undefined, ["texts","inlines"]);
});
