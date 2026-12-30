// Testes da lista de pintura. Cada item é uma linha: rect x,y largura×altura e a cor, ou
// text "..." no ponto da linha de base, com a fonte e a cor. As caixas e as linhas vêm da
// referência.

test("O texto é desenhado na linha de base, com a fonte e a cor dele", (t, P) => {
  t.expect("paint: '<p>hello'", () => paintedIn(P, '<p>hello'), ['text "hello" 8,30 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<p style=\"color: blue\">a <b>b</b> <i>c</i>'", () => paintedIn(P, '<p style="color: blue">a <b>b</b> <i>c</i>'), ['text "a " 8,30 16px Times rgb(0, 0, 255)', 'text "b" 19.102,30 700 16px Times rgb(0, 0, 255)', 'text " " 28,30 16px Times rgb(0, 0, 255)', 'text "c" 32,30 italic 16px Times rgb(0, 0, 255)']);
  t.expect("paint: '<p style=\"font: 20px Helvetica\">x<br>y'", () => paintedIn(P, '<p style="font: 20px Helvetica">x<br>y'), ['text "x" 8,38.4 20px Helvetica rgb(0, 0, 0)', 'text "y" 8,61.4 20px Helvetica rgb(0, 0, 0)']);
  t.expect("paint: '<p style=\"color: blue\">a <span style=\"color: red\">b</span> c'", () => paintedIn(P, '<p style="color: blue">a <span style="color: red">b</span> c'), ['text "a " 8,30 16px Times rgb(0, 0, 255)', 'text "b" 19.102,30 16px Times rgb(255, 0, 0)', 'text " " 27.102,30 16px Times rgb(0, 0, 255)', 'text "c" 31.102,30 16px Times rgb(0, 0, 255)']);
});

test("Um fundo ocupa a caixa da borda", (t, P) => {
  t.expect("paint: '<div style=\"background-color: #fc0\">x</div>'", () => paintedIn(P, '<div style="background-color: #fc0">x</div>'), ['rect 8,8 784×18 rgb(255, 204, 0)', 'text "x" 8,22 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"background-color: #008000; padding: 10px; width: 100px\">x</div>'", () => paintedIn(P, '<div style="background-color: #008000; padding: 10px; width: 100px">x</div>'), ['rect 8,8 120×38 rgb(0, 128, 0)', 'text "x" 18,32 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<p style=\"background-color: pink\">x'", () => paintedIn(P, '<p style="background-color: pink">x'), ['rect 8,16 784×18 rgb(255, 192, 203)', 'text "x" 8,30 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<html style=\"background-color: #eee\"><p>x'", () => paintedIn(P, '<html style="background-color: #eee"><p>x'), ['rect 0,0 800×50 rgb(238, 238, 238)', 'text "x" 8,30 16px Times rgb(0, 0, 0)']);
});

test("Transparente não pinta nada", (t, P) => {
  t.expect("paint: '<div style=\"background-color: transparent; border: 3px solid transparent\">x</div>'", () => paintedIn(P, '<div style="background-color: transparent; border: 3px solid transparent">x</div>'), ['text "x" 11,25 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"padding: 20px\">x</div>'", () => paintedIn(P, '<div style="padding: 20px">x</div>'), ['text "x" 28,42 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"border: 2px solid red; border-top-color: transparent\">x</div>'", () => paintedIn(P, '<div style="border: 2px solid red; border-top-color: transparent">x</div>'), ['rect 8,28 784×2 rgb(255, 0, 0)', 'rect 8,10 2×18 rgb(255, 0, 0)', 'rect 790,10 2×18 rgb(255, 0, 0)', 'text "x" 10,24 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<p style=\"color: transparent\">a <span style=\"color: red\">b</span>'", () => paintedIn(P, '<p style="color: transparent">a <span style="color: red">b</span>'), ['text "b" 19.102,30 16px Times rgb(255, 0, 0)']);
  t.expect("paint: '<p>a <span style=\"color: transparent; background-color: yellow\">b</span>'", () => paintedIn(P, '<p>a <span style="color: transparent; background-color: yellow">b</span>'), ['rect 19.102,16 8×18 rgb(255, 255, 0)', 'text "a " 8,30 16px Times rgb(0, 0, 0)']);
});

test("Cada lado de uma borda é um retângulo próprio", (t, P) => {
  t.expect("paint: '<div style=\"border: 2px solid red\">x</div>'", () => paintedIn(P, '<div style="border: 2px solid red">x</div>'), ['rect 8,8 784×2 rgb(255, 0, 0)', 'rect 8,28 784×2 rgb(255, 0, 0)', 'rect 8,10 2×18 rgb(255, 0, 0)', 'rect 790,10 2×18 rgb(255, 0, 0)', 'text "x" 10,24 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"border-top: 4px solid navy; border-left: 1px solid gray\">x</div>'", () => paintedIn(P, '<div style="border-top: 4px solid navy; border-left: 1px solid gray">x</div>'), ['rect 8,8 784×4 rgb(0, 0, 128)', 'rect 8,12 1×18 rgb(128, 128, 128)', 'text "x" 9,26 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"border: 3px solid; border-color: red green blue orange; height: 20px\"></div>'", () => paintedIn(P, '<div style="border: 3px solid; border-color: red green blue orange; height: 20px"></div>'), ['rect 8,8 784×3 rgb(255, 0, 0)', 'rect 8,31 784×3 rgb(0, 0, 255)', 'rect 8,11 3×20 rgb(255, 165, 0)', 'rect 789,11 3×20 rgb(0, 128, 0)']);
});

test("Primeiro os blocos, depois o texto de todos eles", (t, P) => {
  t.expect("paint: '<div style=\"background-color: #eee\">a<p style=\"background-color: #ccc\">b</p>c</div>'", () => paintedIn(P, '<div style="background-color: #eee">a<p style="background-color: #ccc">b</p>c</div>'), ['rect 8,8 784×86 rgb(238, 238, 238)', 'rect 8,42 784×18 rgb(204, 204, 204)', 'text "a" 8,22 16px Times rgb(0, 0, 0)', 'text "b" 8,56 16px Times rgb(0, 0, 0)', 'text "c" 8,90 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"height: 5px\">tall words</div><div style=\"background-color: #ddd\">c</div>'", () => paintedIn(P, '<div style="height: 5px">tall words</div><div style="background-color: #ddd">c</div>'), ['rect 8,13 784×18 rgb(221, 221, 221)', 'text "tall " 8,22 16px Times rgb(0, 0, 0)', 'text "words" 32.438,22 16px Times rgb(0, 0, 0)', 'text "c" 8,27 16px Times rgb(0, 0, 0)']);
});

test("Fundos em linha ficam embaixo do próprio texto", (t, P) => {
  t.expect("paint: '<p>a <span style=\"background-color: yellow\">marked</span> b'", () => paintedIn(P, '<p>a <span style="background-color: yellow">marked</span> b'), ['rect 19.102,16 47.977×18 rgb(255, 255, 0)', 'text "a " 8,30 16px Times rgb(0, 0, 0)', 'text "marked" 19.102,30 16px Times rgb(0, 0, 0)', 'text " " 67.078,30 16px Times rgb(0, 0, 0)', 'text "b" 71.078,30 16px Times rgb(0, 0, 0)']);
  t.expect("paint: '<div style=\"width: 60px\">x <span style=\"background-color: #9cf\">one two three</span></div>'", () => paintedIn(P, '<div style="width: 60px">x <span style="background-color: #9cf">one two three</span></div>'), ['rect 20,8 23.102×18 rgb(153, 204, 255)', 'text "x " 8,22 16px Times rgb(0, 0, 0)', 'text "one" 20,22 16px Times rgb(0, 0, 0)', 'rect 8,26 59.977×18 rgb(153, 204, 255)', 'text "two " 8,40 16px Times rgb(0, 0, 0)', 'text "three" 36,40 16px Times rgb(0, 0, 0)']);
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkPaint(t, P, (pages, n) => `os ${n} itens pintados nas ${pages} páginas batem com a referência, conferida pixel a pixel com o WebKit`);
});
