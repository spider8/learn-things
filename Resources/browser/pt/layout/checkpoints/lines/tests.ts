// Testes da quebra de linhas. Cada linha aparece com o texto e a largura, sem o espaço
// pendurado no fim; uma linha vazia separa os blocos.

test("As palavras enchem uma linha, uma depois da outra", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 120px\">the quick brown fox jumps over the lazy dog</div>'", () => linesIn(P, '<div style="width: 120px">the quick brown fox jumps over the lazy dog</div>'), ['"the quick brown" 103.977', '"fox jumps over" 96.875', '"the lazy dog" 78.195']);
  t.expect("breakLines: '<div style=\"width: 300px\">the quick brown fox jumps over the lazy dog</div>'", () => linesIn(P, '<div style="width: 300px">the quick brown fox jumps over the lazy dog</div>'), ['"the quick brown fox jumps over the lazy dog" 287.047']);
  t.expect("breakLines: '<p>short'", () => linesIn(P, '<p>short'), ['"short" 32']);
  t.expect("breakLines: '<div style=\"width: 150px\">the SPY in NY got a TV at the TOP of a WAY to SAY why</div>'", () => linesIn(P, '<div style="width: 150px">the SPY in NY got a TV at the TOP of a WAY to SAY why</div>'), ['"the SPY in NY got a" 130.828', '"TV at the TOP of a" 121.93', '"WAY to SAY why" 116.336']);
});

test("O espaço no fim da linha fica pendurado", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 49.296875px\">aaa bbb ccc</div>'", () => linesIn(P, '<div style="width: 49.296875px">aaa bbb ccc</div>'), ['"aaa bbb" 49.305', '"ccc" 21.305']);
  t.expect("breakLines: '<div style=\"width: 49.28125px\">aaa bbb ccc</div>'", () => linesIn(P, '<div style="width: 49.28125px">aaa bbb ccc</div>'), ['"aaa" 21.305', '"bbb" 24', '"ccc" 21.305']);
  t.expect("breakLines: '<div style=\"width: 40px\">aaa      bbb</div>'", () => linesIn(P, '<div style="width: 40px">aaa      bbb</div>'), ['"aaa" 21.305', '"bbb" 24']);
  t.expect("breakLines: '<div style=\"width: 43px\">TA TA TA</div>'", () => linesIn(P, '<div style="width: 43px">TA TA TA</div>'), ['"TA TA" 42.359', '"TA" 20.055']);
  t.expect("breakLines: '<div style=\"width: 42.3px\">TA TA TA</div>'", () => linesIn(P, '<div style="width: 42.3px">TA TA TA</div>'), ['"TA" 19.18', '"TA" 19.18', '"TA" 20.055']);
  t.expect("breakLines: '<div style=\"width: 20px\">xxx-<b> </b>yyy</div>'", () => linesIn(P, '<div style="width: 20px">xxx-<b> </b>yyy</div>'), ['"xxx-" 29.328', '"yyy" 24']);
  t.expect("breakLines: '<p><b>well-</b> known'", () => linesIn(P, '<p><b>well-</b> known'), ['"well- known" 80.43']);
});

test("Uma quebra depois do hífen", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 60px\">a well-known yo-yo trick</div>'", () => linesIn(P, '<div style="width: 60px">a well-known yo-yo trick</div>'), ['"a well-" 43.977', '"known" 43.555', '"yo-yo" 37.328', '"trick" 29.32']);
  t.expect("breakLines: '<div style=\"width: 45px\">x-ray -minus</div>'", () => linesIn(P, '<div style="width: 45px">x-ray -minus</div>'), ['"x-ray -" 43.086', '"minus" 39.117']);
  t.expect("breakLines: '<div style=\"width: 10px\">a-é</div>'", () => linesIn(P, '<div style="width: 10px">a-é</div>'), ['"a-" 12.43', '"é" 7.102']);
  t.expect("breakLines: '<div style=\"width: 10px\">a--b</div>'", () => linesIn(P, '<div style="width: 10px">a--b</div>'), ['"a-" 12.43', '"-" 5.328', '"b" 8']);
  t.expect("breakLines: '<div style=\"width: 10px\">x --y -5</div>'", () => linesIn(P, '<div style="width: 10px">x --y -5</div>'), ['"x" 8', '"-" 5.328', '"-" 5.328', '"y" 8', '"-5" 13.328']);
  t.expect("breakLines: '<div style=\"width: 10px\">a-.b a-,b</div>'", () => linesIn(P, '<div style="width: 10px">a-.b a-,b</div>'), ['"a-.b" 24.43', '"a-,b" 24.43']);
  t.expect("breakLines: '<div style=\"width: 10px\">a-B</div>'", () => linesIn(P, '<div style="width: 10px">a-B</div>'), ['"a-" 12.43', '"B" 10.672']);
});

test("Quebras forçadas", (t, P) => {
  t.expect("breakLines: '<p>a<br>b<br><br>c'", () => linesIn(P, '<p>a<br>b<br><br>c'), ['"a" 7.102', '"b" 8', '"" 0', '"c" 7.102']);
  t.expect("breakLines: '<p>a <br> b'", () => linesIn(P, '<p>a <br> b'), ['"a" 7.102', '"b" 8']);
  t.expect("breakLines: '<p>a<br>'", () => linesIn(P, '<p>a<br>'), ['"a" 7.102']);
  t.expect("breakLines: '<div style=\"width: 50px\">one two<br>three four five</div>'", () => linesIn(P, '<div style="width: 50px">one two<br>three four five</div>'), ['"one" 23.102', '"two" 24', '"three" 31.977', '"four" 26.656', '"five" 24']);
  t.expect("breakLines: '<p>a<br><br>'", () => linesIn(P, '<p>a<br><br>'), ['"a" 7.102', '"" 0']);
});

test("Palavras entre elementos", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 50px\">un<b>break</b>able word</div>'", () => linesIn(P, '<div style="width: 50px">un<b>break</b>able word</div>'), ['"unbreakable" 82.367', '"word" 32.883']);
  t.expect("breakLines: '<div style=\"width: 70px\">a <b>bold</b> <i>italic</i> word</div>'", () => linesIn(P, '<div style="width: 70px">a <b>bold</b> <i>italic</i> word</div>'), ['"a bold" 41.344', '"italic word" 69.766']);
  t.expect("breakLines: '<div style=\"width: 80px\"><span style=\"font-size: 24px\">big</span> small words</div>'", () => linesIn(P, '<div style="width: 80px"><span style="font-size: 24px">big</span> small words</div>'), ['"big small" 69.332', '"words" 39.109']);
});

test("Cada item guarda a caixa, o x e a largura dele", (t, P) => {
  t.expect("breakLines, depois pintado: '<p style=\"color: blue\">a <b>b</b> <i>c</i>'", () => drawnIn(P, '<p style="color: blue">a <b>b</b> <i>c</i>'), ['text "a " 8,30 16px Times rgb(0, 0, 255)', 'text "b" 19.102,30 700 16px Times rgb(0, 0, 255)', 'text " " 28,30 16px Times rgb(0, 0, 255)', 'text "c" 32,30 italic 16px Times rgb(0, 0, 255)']);
  t.expect("breakLines, depois com o layout: '<p><b>bold </b>c'", () => lineBoxesIn(P, '<p><b>bold </b>c'), ['y 16 h 18 baseline 30: "bold "@8 "c"@42.242', '  b 8,16 34.242×18']);
  t.expect("breakLines, depois com o layout: '<p>a <b>b c</b> d'", () => lineBoxesIn(P, '<p>a <b>b c</b> d'), ['y 16 h 18 baseline 30: "a "@8 "b "@19.102 "c"@32 " "@39.102 "d"@43.102', '  b 19.102,16 20×18']);
});

test("Uma palavra maior que a linha", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 50px\">supercalifragilistic word</div>'", () => linesIn(P, '<div style="width: 50px">supercalifragilistic word</div>'), ['"supercalifragilistic" 119.063', '"word" 32.883']);
  t.expect("breakLines: '<div style=\"width: 10px\">a b c</div>'", () => linesIn(P, '<div style="width: 10px">a b c</div>'), ['"a" 7.102', '"b" 8', '"c" 7.102']);
  t.expect("breakLines: '<div style=\"width: 10px\">a\\u00a0b c</div>'", () => linesIn(P, '<div style="width: 10px">a\u00a0b c</div>'), ['"a\u00a0b" 19.102', '"c" 7.102']);
});

test("As páginas que o WebKit desenhou", (t, P) => {
  checkWebKit(t, P, (pages, n) => `as ${n} palavras das ${pages} páginas estão nas mesmas linhas que no WebKit`, undefined, ["words"]);
});
