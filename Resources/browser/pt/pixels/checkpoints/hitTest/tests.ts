// Testes do teste de clique. Cada ponto aparece com o elemento embaixo dele e, quando há, o
// endereço do link acima desse elemento. Cada ponto foi clicado no WebKit também.

test("O texto pertence ao elemento que o contém", (t, P) => {
  t.expect("hitTest: '<p>plain <b id=b>bold</b> <i id=i>italic</i></p>'", () => hitsIn(P, '<p>plain <b id=b>bold</b> <i id=i>italic</i></p>', [[20,24],[50,24],[90,24]]), ['20,24 p', '50,24 b#b', '90,24 i#i']);
});

test("Um bloco pega os cliques onde não tem texto", (t, P) => {
  t.expect("hitTest: '<p>plain <b id=b>bold</b> <i id=i>italic</i></p>'", () => hitsIn(P, '<p>plain <b id=b>bold</b> <i id=i>italic</i></p>', [[400,24]]), ['400,24 p']);
  t.expect("hitTest: '<div id=d style=\"height: 60px; padding: 10px; background-color: #eee\"><p id=p style=\"margin: 0\">x</p></div>'", () => hitsIn(P, '<div id=d style="height: 60px; padding: 10px; background-color: #eee"><p id=p style="margin: 0">x</p></div>', [[400,25],[400,70],[9,80]]), ['400,25 p#p', '400,70 div#d', '9,80 div#d']);
  t.expect("hitTest: '<div id=d>text<p id=p>para</p></div>'", () => hitsIn(P, '<div id=d>text<p id=p>para</p></div>', [[400,16],[400,30]]), ['400,16 div#d', '400,30 div#d']);
});

test("As margens são do pai, e abaixo de tudo está o html", (t, P) => {
  t.expect("hitTest: '<p id=a>a</p><p id=b>b</p>'", () => hitsIn(P, '<p id=a>a</p><p id=b>b</p>', [[100,40],[100,5],[100,75],[795,60]]), ['100,40 body', '100,5 html', '100,75 html', '795,60 html']);
  t.expect("hitTest: '<div id=d style=\"height: 60px; padding: 10px; background-color: #eee\"><p id=p style=\"margin: 0\">x</p></div>'", () => hitsIn(P, '<div id=d style="height: 60px; padding: 10px; background-color: #eee"><p id=p style="margin: 0">x</p></div>', [[400,200]]), ['400,200 html']);
});

test("O texto fica acima dos blocos, e o texto seguinte acima do anterior", (t, P) => {
  t.expect("hitTest: '<div id=a style=\"height: 5px\">tall words</div><div id=c style=\"background-color: #ddd; height: 40px\">c</div>'", () => hitsIn(P, '<div id=a style="height: 5px">tall words</div><div id=c style="background-color: #ddd; height: 40px">c</div>', [[40,20],[12,20],[100,20],[100,10]]), ['40,20 div#a', '12,20 div#c', '100,20 div#c', '100,10 div#a']);
  t.expect("hitTest: '<p id=a style=\"line-height: 2px; font-size: 30px; margin: 30px 0\">Big</p><p id=b>next</p>'", () => hitsIn(P, '<p id=a style="line-height: 2px; font-size: 30px; margin: 30px 0">Big</p><p id=b>next</p>', [[15,20],[15,40],[300,40],[300,31]]), ['15,20 p#a', '15,40 p#a', '300,40 body', '300,31 p#a']);
  t.expect("hitTest: '<p id=p style=\"font-size: 30px; line-height: 10px; margin: 30px 0\"><i id=a>Big</i><br><b id=b>Big</b></p>'", () => hitsIn(P, '<p id=p style="font-size: 30px; line-height: 10px; margin: 30px 0"><i id=a>Big</i><br><b id=b>Big</b></p>', [[15,24],[15,34],[15,54]]), ['15,24 i#a', '15,34 b#b', '15,54 b#b']);
});

test("Um clique é um pixel inteiro, e a caixa acaba antes da borda do fim", (t, P) => {
  t.expect("hitTest: '<p id=a style=\"margin: 0; height: 10.5px\"></p><p id=b style=\"margin: 0; height: 20px\"></p>'", () => hitsIn(P, '<p id=a style="margin: 0; height: 10.5px"></p><p id=b style="margin: 0; height: 20px"></p>', [[100,17],[100,18],[100,38],[100,39]]), ['100,17 p#a', '100,18 p#b', '100,38 p#b', '100,39 html']);
  t.expect("hitTest: '<div id=d style=\"margin-left: 10.5px; width: 20.25px; height: 20px\"></div>'", () => hitsIn(P, '<div id=d style="margin-left: 10.5px; width: 20.25px; height: 20px"></div>', [[17,10],[18,10],[38,10],[39,10]]), ['17,10 body', '18,10 div#d', '38,10 div#d', '39,10 body']);
  t.expect("hitTest: '<p id=a style=\"margin: 0\">a</p>'", () => hitsIn(P, '<p id=a style="margin: 0">a</p>', [[791,10],[792,10],[100,25],[100,26]]), ['791,10 p#a', '792,10 html', '100,25 p#a', '100,26 html']);
  t.expect("hitTest: '<p id=a style=\"margin: 0\">a</p>'", () => hitsIn(P, '<p id=a style="margin: 0">a</p>', [[7,10],[8,10],[100,7],[100,8]]), ['7,10 html', '8,10 p#a', '100,7 html', '100,8 p#a']);
  t.expect("hitTest: '<p id=a style=\"margin: 0; height: 10.5px\"></p><div id=e></div>'", () => hitsIn(P, '<p id=a style="margin: 0; height: 10.5px"></p><div id=e></div>', [[100,17],[100,18],[100,19]]), ['100,17 p#a', '100,18 p#a', '100,19 html']);
});

test("O link acima do elemento", (t, P) => {
  t.expect("hitTest: '<p id=p><a id=l href=\"two.html\">a <b id=b>bold</b> link</a> text'", () => hitsIn(P, '<p id=p><a id=l href="two.html">a <b id=b>bold</b> link</a> text', [[10,24],[25,24],[60,24],[90,24],[300,24]]), ['10,24 a#l → two.html', '25,24 b#b → two.html', '60,24 a#l → two.html', '90,24 p#p', '300,24 p#p']);
});

test("Um link sem endereço não é um link", (t, P) => {
  t.expect("linkAt(#a): '<a id=a href=\"x.html\">x</a>'", () => linkFrom(P, '<a id=a href="x.html">x</a>', 'a'), 'x.html');
  t.expect("linkAt(#i): '<a href=\"out.html\"><b><i id=i>deep</i></b></a>'", () => linkFrom(P, '<a href="out.html"><b><i id=i>deep</i></b></a>', 'i'), 'out.html');
  t.expect("linkAt(#a): '<a id=a>no href</a>'", () => linkFrom(P, '<a id=a>no href</a>', 'a'), null);
  t.expect("linkAt(#p): '<p id=p>x'", () => linkFrom(P, '<p id=p>x', 'p'), null);
  t.expect("linkAt(#s): '<span id=s href=\"x.html\">x'", () => linkFrom(P, '<span id=s href="x.html">x', 's'), null);
  t.expect("linkAt(#s): '<a href=\"\"><span id=s>empty</span></a>'", () => linkFrom(P, '<a href=""><span id=s>empty</span></a>', 's'), '');
  t.expect("linkAt(#i): '<a href=\"out.html\"><b><a id=i>inner</a></b></a>'", () => linkFrom(P, '<a href="out.html"><b><a id=i>inner</a></b></a>', 'i'), 'out.html');
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkWebKit(t, P, (pages, n) => `os ${n} pontos das ${pages} páginas acertam o mesmo elemento que no WebKit`, ['hit'], ['hits']);
});
