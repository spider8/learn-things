// Tests of the box tree. Each box is one line, indented two spaces per level: block p,
// inline b, anonymous, text "..." and break. The styles come from the reference cascade.

test("Every element gets a box, and display: none gets none", (t, P) => {
  t.expect("buildBoxes: '<p>a</p><div style=\"display: none\">x</div>'", () => shownBoxes(P, '<p>a</p><div style="display: none">x</div>'), ['block html', '  block body', '    block p', '      text "a"']);
  t.expect("buildBoxes: '<p>a<span style=\"display: none\">b</span>c'", () => shownBoxes(P, '<p>a<span style="display: none">b</span>c'), ['block html', '  block body', '    block p', '      text "a"', '      text "c"']);
  t.expect("buildBoxes: '<title>t</title><p>x'", () => shownBoxes(P, '<title>t</title><p>x'), ['block html', '  block body', '    block p', '      text "x"']);
  t.expect("buildBoxes: '<p>a<br style=\"display: none\">b'", () => shownBoxes(P, '<p>a<br style="display: none">b'), ['block html', '  block body', '    block p', '      text "a"', '      text "b"']);
});

test("Blocks and inline boxes", (t, P) => {
  t.expect("buildBoxes: '<p>a <b>b</b> <i>c</i></p>'", () => shownBoxes(P, '<p>a <b>b</b> <i>c</i></p>'), ['block html', '  block body', '    block p', '      text "a "', '      inline b', '        text "b"', '      text " "', '      inline i', '        text "c"']);
  t.expect("buildBoxes: '<div><span>a</span></div>'", () => shownBoxes(P, '<div><span>a</span></div>'), ['block html', '  block body', '    block div', '      inline span', '        text "a"']);
  t.expect("buildBoxes: '<p>a<br>b'", () => shownBoxes(P, '<p>a<br>b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p style=\"display: inline\">a</p><p style=\"display: inline\">b</p>'", () => shownBoxes(P, '<p style="display: inline">a</p><p style="display: inline">b</p>'), ['block html', '  block body', '    inline p', '      text "a"', '    inline p', '      text "b"']);
  t.expect("buildBoxes: '<p>a<br style=\"display: block\">b'", () => shownBoxes(P, '<p>a<br style="display: block">b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p>a<b style=\"padding: 5px\"></b>c'", () => shownBoxes(P, '<p>a<b style="padding: 5px"></b>c'), ['block html', '  block body', '    block p', '      text "a"', '      inline b', '      text "c"']);
});

test("Text beside a block goes into an anonymous block", (t, P) => {
  t.expect("buildBoxes: '<div>text<p>para</p>more</div>'", () => shownBoxes(P, '<div>text<p>para</p>more</div>'), ['block html', '  block body', '    block div', '      anonymous', '        text "text"', '      block p', '        text "para"', '      anonymous', '        text "more"']);
  t.expect("buildBoxes: '<div><span>a</span><p>b</p></div>'", () => shownBoxes(P, '<div><span>a</span><p>b</p></div>'), ['block html', '  block body', '    block div', '      anonymous', '        inline span', '          text "a"', '      block p', '        text "b"']);
  t.expect("buildBoxes: '<div>a<div>b</div></div>'", () => shownBoxes(P, '<div>a<div>b</div></div>'), ['block html', '  block body', '    block div', '      anonymous', '        text "a"', '      block div', '        text "b"']);
  t.expect("buildBoxes: '<span style=\"display: block\">a</span>b'", () => shownBoxes(P, '<span style="display: block">a</span>b'), ['block html', '  block body', '    block span', '      text "a"', '    anonymous', '      text "b"']);
  t.expect("buildBoxes: '<div> a  b <p>c</p> d </div>'", () => shownBoxes(P, '<div> a  b <p>c</p> d </div>'), ['block html', '  block body', '    block div', '      anonymous', '        text "a b"', '      block p', '        text "c"', '      anonymous', '        text "d"']);
  t.expect("buildBoxes: '<div><p>a</p><br><p>b</p></div>'", () => shownBoxes(P, '<div><p>a</p><br><p>b</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      anonymous', '        break', '      block p', '        text "b"']);
});

test("Whitespace between blocks disappears", (t, P) => {
  t.expect("buildBoxes: '<div>\\n  <p>a</p>\\n  <p>b</p>\\n</div>'", () => shownBoxes(P, '<div>\n  <p>a</p>\n  <p>b</p>\n</div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      block p', '        text "b"']);
  t.expect("buildBoxes: '<div> <span> </span> <p>x</p></div>'", () => shownBoxes(P, '<div> <span> </span> <p>x</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "x"']);
  t.expect("buildBoxes: '<div><p>a</p> <!-- c --> <p>b</p></div>'", () => shownBoxes(P, '<div><p>a</p> <!-- c --> <p>b</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      block p', '        text "b"']);
  t.expect("buildBoxes: '<div><p>a</p>\\u00a0<p>b</p></div>'", () => shownBoxes(P, '<div><p>a</p>\u00a0<p>b</p></div>'), ['block html', '  block body', '    block div', '      block p', '        text "a"', '      anonymous', '        text "\u00a0"', '      block p', '        text "b"']);
});

test("Spaces collapse, even across elements", (t, P) => {
  t.expect("buildBoxes: '<p>  a   b  </p>'", () => shownBoxes(P, '<p>  a   b  </p>'), ['block html', '  block body', '    block p', '      text "a b"']);
  t.expect("buildBoxes: '<p>\\tx\\n\\ny</p>'", () => shownBoxes(P, '<p>\tx\n\ny</p>'), ['block html', '  block body', '    block p', '      text "x y"']);
  t.expect("buildBoxes: '<p><b>a </b> <i> b</i></p>'", () => shownBoxes(P, '<p><b>a </b> <i> b</i></p>'), ['block html', '  block body', '    block p', '      inline b', '        text "a "', '      inline i', '        text "b"']);
  t.expect("buildBoxes: '<p>a<span> </span> b</p>'", () => shownBoxes(P, '<p>a<span> </span> b</p>'), ['block html', '  block body', '    block p', '      text "a"', '      inline span', '        text " "', '      text "b"']);
  t.expect("buildBoxes: '<p>a <b> b</b></p>'", () => shownBoxes(P, '<p>a <b> b</b></p>'), ['block html', '  block body', '    block p', '      text "a "', '      inline b', '        text "b"']);
  t.expect("buildBoxes: '<p>a <b> </b> </p>'", () => shownBoxes(P, '<p>a <b> </b> </p>'), ['block html', '  block body', '    block p', '      text "a"', '      inline b']);
  t.expect("buildBoxes: '<p>a\\u00a0 \\u00a0b</p>'", () => shownBoxes(P, '<p>a\u00a0 \u00a0b</p>'), ['block html', '  block body', '    block p', '      text "a\u00a0 \u00a0b"']);
  t.expect("buildBoxes: '<p>a\\fb</p>'", () => shownBoxes(P, '<p>a\fb</p>'), ['block html', '  block body', '    block p', '      text "a\\fb"']);
});

test("Spaces around a line break", (t, P) => {
  t.expect("buildBoxes: '<p>a<br> b </p>'", () => shownBoxes(P, '<p>a<br> b </p>'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p>a <br>b'", () => shownBoxes(P, '<p>a <br>b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p>a<br><br>b'", () => shownBoxes(P, '<p>a<br><br>b'), ['block html', '  block body', '    block p', '      text "a"', '      break', '      break', '      text "b"']);
  t.expect("buildBoxes: '<p><br> a'", () => shownBoxes(P, '<p><br> a'), ['block html', '  block body', '    block p', '      break', '      text "a"']);
  t.expect("buildBoxes: '<p>a <b> </b><br>b'", () => shownBoxes(P, '<p>a <b> </b><br>b'), ['block html', '  block body', '    block p', '      text "a"', '      inline b', '      break', '      text "b"']);
});

test("Text and anonymous blocks take their style from the box around them", (t, P) => {
  t.expect("buildBoxes, then painted: '<p style=\"color: red; font-size: 20px\">a <b>b</b>'", () => drawnIn(P, '<p style="color: red; font-size: 20px">a <b>b</b>'), ['text "a " 8,38 20px Times rgb(255, 0, 0)', 'text "b" 21.877,38 700 20px Times rgb(255, 0, 0)']);
  t.expect("buildBoxes, then laid out: '<div style=\"padding: 10px; border: 2px solid; margin: 5px\">text<p>para</p></div>'", () => blocksIn(P, '<div style="padding: 10px; border: 2px solid; margin: 5px">text<p>para</p></div>'), ['html 0,0 800×108', 'body 8,8 784×92', 'div 13,8 774×92', 'anonymous 25,20 750×18', 'p 25,54 750×18']);
  t.expect("buildBoxes, then painted: '<div style=\"background-color: yellow; color: red\">text<p>para</p></div>'", () => drawnIn(P, '<div style="background-color: yellow; color: red">text<p>para</p></div>'), ['rect 8,8 784×52 rgb(255, 255, 0)', 'text "text" 8,22 16px Times rgb(255, 0, 0)', 'text "para" 8,56 16px Times rgb(255, 0, 0)']);
});

test("The pages WebKit drew", (t, P) => {
  checkWebKit(t, P, (pages, n) => `all ${n} boxes and pieces of text on the ${pages} pages match WebKit`, undefined, ["rects","inlines","texts"]);
});
