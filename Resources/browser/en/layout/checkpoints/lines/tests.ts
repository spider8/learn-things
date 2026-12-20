// Tests of line breaking. Each line is shown as its text and its width, without the space that
// hangs at its end; a blank line separates the blocks.

test("Words fill a line, one after another", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 120px\">the quick brown fox jumps over the lazy dog</div>'", () => linesIn(P, '<div style="width: 120px">the quick brown fox jumps over the lazy dog</div>'), ['"the quick brown" 103.977', '"fox jumps over" 96.875', '"the lazy dog" 78.195']);
  t.expect("breakLines: '<div style=\"width: 300px\">the quick brown fox jumps over the lazy dog</div>'", () => linesIn(P, '<div style="width: 300px">the quick brown fox jumps over the lazy dog</div>'), ['"the quick brown fox jumps over the lazy dog" 287.047']);
  t.expect("breakLines: '<p>short'", () => linesIn(P, '<p>short'), ['"short" 32']);
  t.expect("breakLines: '<div style=\"width: 150px\">the SPY in NY got a TV at the TOP of a WAY to SAY why</div>'", () => linesIn(P, '<div style="width: 150px">the SPY in NY got a TV at the TOP of a WAY to SAY why</div>'), ['"the SPY in NY got a" 130.828', '"TV at the TOP of a" 121.93', '"WAY to SAY why" 116.336']);
});

test("The space at the end of a line hangs", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 49.296875px\">aaa bbb ccc</div>'", () => linesIn(P, '<div style="width: 49.296875px">aaa bbb ccc</div>'), ['"aaa bbb" 49.305', '"ccc" 21.305']);
  t.expect("breakLines: '<div style=\"width: 49.28125px\">aaa bbb ccc</div>'", () => linesIn(P, '<div style="width: 49.28125px">aaa bbb ccc</div>'), ['"aaa" 21.305', '"bbb" 24', '"ccc" 21.305']);
  t.expect("breakLines: '<div style=\"width: 40px\">aaa      bbb</div>'", () => linesIn(P, '<div style="width: 40px">aaa      bbb</div>'), ['"aaa" 21.305', '"bbb" 24']);
});

test("A break after a hyphen", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 60px\">a well-known yo-yo trick</div>'", () => linesIn(P, '<div style="width: 60px">a well-known yo-yo trick</div>'), ['"a well-" 43.977', '"known" 43.555', '"yo-yo" 37.328', '"trick" 29.32']);
  t.expect("breakLines: '<div style=\"width: 45px\">x-ray -minus</div>'", () => linesIn(P, '<div style="width: 45px">x-ray -minus</div>'), ['"x-ray -" 43.086', '"minus" 39.117']);
  t.expect("breakLines: '<div style=\"width: 30px\">a--b 1-2</div>'", () => linesIn(P, '<div style="width: 30px">a--b 1-2</div>'), ['"a--b" 25.758', '"1-2" 21.328']);
});

test("Forced breaks", (t, P) => {
  t.expect("breakLines: '<p>a<br>b<br><br>c'", () => linesIn(P, '<p>a<br>b<br><br>c'), ['"a" 7.102', '"b" 8', '"" 0', '"c" 7.102']);
  t.expect("breakLines: '<p>a <br> b'", () => linesIn(P, '<p>a <br> b'), ['"a" 7.102', '"b" 8']);
  t.expect("breakLines: '<p>a<br>'", () => linesIn(P, '<p>a<br>'), ['"a" 7.102']);
  t.expect("breakLines: '<div style=\"width: 50px\">one two<br>three four five</div>'", () => linesIn(P, '<div style="width: 50px">one two<br>three four five</div>'), ['"one" 23.102', '"two" 24', '"three" 31.977', '"four" 26.656', '"five" 24']);
});

test("Words across elements", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 50px\">un<b>break</b>able word</div>'", () => linesIn(P, '<div style="width: 50px">un<b>break</b>able word</div>'), ['"unbreakable" 82.367', '"word" 32.883']);
  t.expect("breakLines: '<div style=\"width: 70px\">a <b>bold</b> <i>italic</i> word</div>'", () => linesIn(P, '<div style="width: 70px">a <b>bold</b> <i>italic</i> word</div>'), ['"a bold" 41.344', '"italic word" 69.766']);
  t.expect("breakLines: '<div style=\"width: 80px\"><span style=\"font-size: 24px\">big</span> small words</div>'", () => linesIn(P, '<div style="width: 80px"><span style="font-size: 24px">big</span> small words</div>'), ['"big small" 69.332', '"words" 39.109']);
});

test("A word longer than the line", (t, P) => {
  t.expect("breakLines: '<div style=\"width: 50px\">supercalifragilistic word</div>'", () => linesIn(P, '<div style="width: 50px">supercalifragilistic word</div>'), ['"supercalifragilistic" 119.063', '"word" 32.883']);
  t.expect("breakLines: '<div style=\"width: 10px\">a b c</div>'", () => linesIn(P, '<div style="width: 10px">a b c</div>'), ['"a" 7.102', '"b" 8', '"c" 7.102']);
});

test("The pages WebKit drew", (t, P) => {
  checkWebKit(t, P, (pages, n) => `all ${n} words on the ${pages} pages are on the same lines as in WebKit`, undefined, ["words"]);
});
