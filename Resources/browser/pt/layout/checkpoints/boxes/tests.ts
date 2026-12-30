// Testes da árvore de caixas. Cada caixa é uma linha, com dois espaços por nível: block p,
// inline b, anonymous, text "..." e break. Os estilos vêm da cascata de referência.

test("Todo elemento ganha uma caixa, e display: none não ganha nenhuma", (t, P) => {
  t.expect("buildBoxes: '<p>a</p><div style=\"display: none\">x</div>'", () => shownBoxes(P, '<p>a</p><div style="display: none">x</div>'), ['block html', '  block body', '    block p', '      text "a"']);
  t.expect("buildBoxes: '<p>a<span style=\"display: none\">b</span>c'", () => shownBoxes(P, '<p>a<span style="display: none">b</span>c'), ['block html', '  block body', '    block p', '      text "a"', '      text "c"']);
  t.expect("buildBoxes: '<title>t</title><p>x'", () => shownBoxes(P, '<title>t</title><p>x'), ['block html', '  block body', '    block p', '      text "x"']);
  t.expect("buildBoxes: '<p>a<br style=\"display: none\">b'", () => shownBoxes(P, '<p>a<br style="display: none">b'), ['block html', '  block body', '    block p', '      text "a"', '      text "b"']);
});

test("Blocos e caixas em linha", (t, P) => {
  t.expect("buildBoxes: '<p>a <b>b</b> <i>c</i></p>'", () => shownBoxes(P, '<p>a <b>b</b> <i>c</i></p>'), ['block html', '  block body', '    block p', '      text "a "', '      inline b', '        text "b"', '      text " "', '      inline i', '        text "c"']);
  t.expect("buildBoxes: '<div><span>a</span></div>'", () => shownBoxes(P, '<div><span>a</span></div>'), ['block html', '  block body', '    block div', '      inline span', '        text "a"']);
  t.expect("buildBoxes: '<p>a<br>b'", () => shownBoxes(P, '<p>a<br>b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p style=\"display: inline\">a</p><p style=\"display: inline\">b</p>'", () => shownBoxes(P, '<p style="display: inline">a</p><p style="display: inline">b</p>'), ['block html', '  block body', '    inline p', '      text "a"', '    inline p', '      text "b"']);
  t.expect("buildBoxes: '<p>a<br style=\"display: block\">b'", () => shownBoxes(P, '<p>a<br style="display: block">b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p>a<b style=\"padding: 5px\"></b>c'", () => shownBoxes(P, '<p>a<b style="padding: 5px"></b>c'), ['block html', '  block body', '    block p', '      text "a"', '      inline b', '      text "c"']);
});

test("Texto ao lado de um bloco vai para um bloco anônimo", (t, P) => {
  t.expect("buildBoxes: '<div>text<p>para</p>more</div>'", () => shownBoxes(P, '<div>text<p>para</p>more</div>'), ['block html', '  block body', '    block div', '      anonymous', '        text "text"', '      block p', '        text "para"', '      anonymous', '        text "more"']);
  t.expect("buildBoxes: '<div><span>a</span><p>b</p></div>'", () => shownBoxes(P, '<div><span>a</span><p>b</p></div>'), ['block html', '  block body', '    block div', '      anonymous', '        inline span', '          text "a"', '      block p', '        text "b"']);
  t.expect("buildBoxes: '<div>a<div>b</div></div>'", () => shownBoxes(P, '<div>a<div>b</div></div>'), ['block html', '  block body', '    block div', '      anonymous', '        text "a"', '      block div', '        text "b"']);
  t.expect("buildBoxes: '<span style=\"display: block\">a</span>b'", () => shownBoxes(P, '<span style="display: block">a</span>b'), ['block html', '  block body', '    block span', '      text "a"', '    anonymous', '      text "b"']);
  t.expect("buildBoxes: '<div> a  b <p>c</p> d </div>'", () => shownBoxes(P, '<div> a  b <p>c</p> d </div>'), ['block html', '  block body', '    block div', '      anonymous', '        text "a b"', '      block p', '        text "c"', '      anonymous', '        text "d"']);
  t.expect("buildBoxes: '<div><p>a</p><br><p>b</p></div>'", () => shownBoxes(P, '<div><p>a</p><br><p>b</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      anonymous', '        break', '      block p', '        text "b"']);
});

test("O espaço entre blocos some", (t, P) => {
  t.expect("buildBoxes: '<div>\\n  <p>a</p>\\n  <p>b</p>\\n</div>'", () => shownBoxes(P, '<div>\n  <p>a</p>\n  <p>b</p>\n</div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      block p', '        text "b"']);
  t.expect("buildBoxes: '<div> <span> </span> <p>x</p></div>'", () => shownBoxes(P, '<div> <span> </span> <p>x</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "x"']);
  t.expect("buildBoxes: '<div><p>a</p> <!-- c --> <p>b</p></div>'", () => shownBoxes(P, '<div><p>a</p> <!-- c --> <p>b</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      block p', '        text "b"']);
  t.expect("buildBoxes: '<div><p>a</p>\\u00a0<p>b</p></div>'", () => shownBoxes(P, '<div><p>a</p>\u00a0<p>b</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      anonymous', '        text "\u00a0"', '      block p', '        text "b"']);
});

test("Os espaços se juntam, mesmo entre elementos", (t, P) => {
  t.expect("buildBoxes: '<p>  a   b  </p>'", () => shownBoxes(P, '<p>  a   b  </p>'), ['block html', '  block body', '    block p', '      text "a b"']);
  t.expect("buildBoxes: '<p>\\tx\\n\\ny</p>'", () => shownBoxes(P, '<p>\tx\n\ny</p>'), ['block html', '  block body', '    block p', '      text "x y"']);
  t.expect("buildBoxes: '<p><b>a </b> <i> b</i></p>'", () => shownBoxes(P, '<p><b>a </b> <i> b</i></p>'), ['block html', '  block body', '    block p', '      inline b', '        text "a "', '      inline i', '        text "b"']);
  t.expect("buildBoxes: '<p>a<span> </span> b</p>'", () => shownBoxes(P, '<p>a<span> </span> b</p>'), ['block html', '  block body', '    block p', '      text "a"', '      inline span', '        text " "', '      text "b"']);
  t.expect("buildBoxes: '<p>a <b> b</b></p>'", () => shownBoxes(P, '<p>a <b> b</b></p>'), ['block html', '  block body', '    block p', '      text "a "', '      inline b', '        text "b"']);
  t.expect("buildBoxes: '<p>a <b> </b> </p>'", () => shownBoxes(P, '<p>a <b> </b> </p>'), ['block html', '  block body', '    block p', '      text "a"', '      inline b']);
  t.expect("buildBoxes: '<p>a\\u00a0 \\u00a0b</p>'", () => shownBoxes(P, '<p>a\u00a0 \u00a0b</p>'), ['block html', '  block body', '    block p', '      text "a\u00a0 \u00a0b"']);
  t.expect("buildBoxes: '<p>a\\fb</p>'", () => shownBoxes(P, '<p>a\fb</p>'), ['block html', '  block body', '    block p', '      text "a\\fb"']);
});

test("Espaços em volta de uma quebra de linha", (t, P) => {
  t.expect("buildBoxes: '<p>a<br> b </p>'", () => shownBoxes(P, '<p>a<br> b </p>'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p>a <br>b'", () => shownBoxes(P, '<p>a <br>b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p>a<br><br>b'", () => shownBoxes(P, '<p>a<br><br>b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p><br> a'", () => shownBoxes(P, '<p><br> a'), ['block html', '  block body', '    block p', '      break', '      text "a"']);
  t.expect("buildBoxes: '<p>a <b> </b><br>b'", () => shownBoxes(P, '<p>a <b> </b><br>b'), ['block html', '  block body', '    block p', '      text "a"', '      inline b', '      break', '      text "b"']);
});

test("O texto e o bloco anônimo tiram o estilo da caixa em volta", (t, P) => {
  t.expect("buildBoxes, depois pintado: '<p style=\"color: red; font-size: 20px\">a <b>b</b>'", () => drawnIn(P, '<p style="color: red; font-size: 20px">a <b>b</b>'), ['text "a " 8,38 20px Times rgb(255, 0, 0)', 'text "b" 21.877,38 700 20px Times rgb(255, 0, 0)']);
  t.expect("buildBoxes, depois com o layout: '<div style=\"padding: 10px; border: 2px solid; margin: 5px\">text<p>para</p></div>'", () => blocksIn(P, '<div style="padding: 10px; border: 2px solid; margin: 5px">text<p>para</p></div>'), ['html 0,0 800×108', 'body 8,8 784×92', 'div 13,8 774×92', 'anonymous 25,20 750×18', 'p 25,54 750×18']);
  t.expect("buildBoxes, depois pintado: '<div style=\"background-color: yellow; color: red\">text<p>para</p></div>'", () => drawnIn(P, '<div style="background-color: yellow; color: red">text<p>para</p></div>'), ['rect 8,8 784×52 rgb(255, 255, 0)', 'text "text" 8,22 16px Times rgb(255, 0, 0)', 'text "para" 8,56 16px Times rgb(255, 0, 0)']);
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkWebKit(t, P, (pages, n) => `as ${n} caixas e trechos de texto das ${pages} páginas batem com o WebKit`, undefined, ["rects","inlines","texts"]);
});
