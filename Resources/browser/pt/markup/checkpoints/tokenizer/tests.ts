// Testes do tokenizador. Cada token aparece do jeito que seria escrito: <p id="a">, </p>, o texto
// entre aspas, <!--comentário--> e <!DOCTYPE html>.

test("Texto sem tags é um token de texto", (t, P) => {
  t.expect("tokenize('Hello, world')", () => shownTokens(P.tokenize('Hello, world')), ['"Hello, world"']);
  t.expect("tokenize('one\\ntwo  three')", () => shownTokens(P.tokenize('one\ntwo  three')), ['"one\\ntwo  three"']);
  t.expect("tokenize('')", () => shownTokens(P.tokenize('')), []);
});

test("Tags de início e de fim, com o nome em minúsculas", (t, P) => {
  t.expect("tokenize('<p>Hi</p>')", () => shownTokens(P.tokenize('<p>Hi</p>')), ['<p>', '"Hi"', '</p>']);
  t.expect("tokenize('<P>Hi</P>')", () => shownTokens(P.tokenize('<P>Hi</P>')), ['<p>', '"Hi"', '</p>']);
  t.expect("tokenize('<ul><li>one<li>two</ul>')", () => shownTokens(P.tokenize('<ul><li>one<li>two</ul>')), ['<ul>', '<li>', '"one"', '<li>', '"two"', '</ul>']);
  t.expect("tokenize('<h1 >Title</h1 >')", () => shownTokens(P.tokenize('<h1 >Title</h1 >')), ['<h1>', '"Title"', '</h1>']);
});

test("Valores de atributo: aspas duplas, simples, sem aspas, nenhum", (t, P) => {
  t.expect("tokenize('<a href=\"x.html\">')", () => shownTokens(P.tokenize('<a href="x.html">')), ['<a href="x.html">']);
  t.expect("tokenize('<a title=\\'say \"hi\"\\'>')", () => shownTokens(P.tokenize('<a title=\'say "hi"\'>')), ['<a title="say \\"hi\\"">']);
  t.expect("tokenize('<p data-n=2 class=big>')", () => shownTokens(P.tokenize('<p data-n=2 class=big>')), ['<p data-n="2" class="big">']);
  t.expect("tokenize('<input disabled>')", () => shownTokens(P.tokenize('<input disabled>')), ['<input disabled="">']);
  t.expect("tokenize('<p\\nclass=\"a\"\\n  id = top>x')", () => shownTokens(P.tokenize('<p\nclass="a"\n  id = top>x')), ['<p class="a" id="top">', '"x"']);
  t.expect("tokenize('<p\\tid=a\\fclass=b>')", () => shownTokens(P.tokenize('<p\tid=a\fclass=b>')), ['<p id="a" class="b">']);
  t.expect("tokenize('<p id=a\\u00a0class=b>')", () => shownTokens(P.tokenize('<p id=a\u00a0class=b>')), ['<p id="a\u00a0class=b">']);
  t.expect("tokenize('<a href=?a=1&amp;b=2>')", () => shownTokens(P.tokenize('<a href=?a=1&amp;b=2>')), ['<a href="?a=1&b=2">']);
});

test("Nomes de atributo em minúsculas, e vale o primeiro", (t, P) => {
  t.expect("tokenize('<p ID=a>')", () => shownTokens(P.tokenize('<p ID=a>')), ['<p id="a">']);
  t.expect("tokenize('<p id=a ID=b>')", () => shownTokens(P.tokenize('<p id=a ID=b>')), ['<p id="a">']);
  t.expect("tokenize('<p class=x class=y title=z>')", () => shownTokens(P.tokenize('<p class=x class=y title=z>')), ['<p class="x" title="z">']);
});

test("Tags que se fecham e tags de fim estranhas", (t, P) => {
  t.expect("tokenize('<br/><hr />')", () => shownTokens(P.tokenize('<br/><hr />')), ['<br/>', '<hr/>']);
  t.expect("tokenize('<img src=a.png/>')", () => shownTokens(P.tokenize('<img src=a.png/>')), ['<img src="a.png/">']);
  t.expect("tokenize('</p class=x>')", () => shownTokens(P.tokenize('</p class=x>')), ['</p>']);
  t.expect("tokenize('a</>b')", () => shownTokens(P.tokenize('a</>b')), ['"ab"']);
});

test("Comentários e o doctype", (t, P) => {
  t.expect("tokenize('<!DOCTYPE html><!-- note -->')", () => shownTokens(P.tokenize('<!DOCTYPE html><!-- note -->')), ['<!DOCTYPE html>', '<!-- note -->']);
  t.expect("tokenize('<!doctype HTML>')", () => shownTokens(P.tokenize('<!doctype HTML>')), ['<!DOCTYPE html>']);
  t.expect("tokenize('<!---->x<!-- a -- b -->')", () => shownTokens(P.tokenize('<!---->x<!-- a -- b -->')), ['<!---->', '"x"', '<!-- a -- b -->']);
  t.expect("tokenize('<!-->a<!--->b')", () => shownTokens(P.tokenize('<!-->a<!--->b')), ['<!---->', '"a"', '<!---->', '"b"']);
  t.expect("tokenize('<!-- never closed')", () => shownTokens(P.tokenize('<!-- never closed')), ['<!-- never closed-->']);
  t.expect("tokenize('<!-- ends in dashes --')", () => shownTokens(P.tokenize('<!-- ends in dashes --')), ['<!-- ends in dashes -->']);
  t.expect("tokenize('<!--a--!>b')", () => shownTokens(P.tokenize('<!--a--!>b')), ['<!--a-->', '"b"']);
  t.expect("tokenize('<?xml version=\"1.0\"?>')", () => shownTokens(P.tokenize('<?xml version="1.0"?>')), ['<!--?xml version="1.0"?-->']);
  t.expect("tokenize('</ 3>')", () => shownTokens(P.tokenize('</ 3>')), ['<!-- 3-->']);
  t.expect("tokenize('</]>x')", () => shownTokens(P.tokenize('</]>x')), ['<!--]-->', '"x"']);
  t.expect("tokenize('<!-- one dash -')", () => shownTokens(P.tokenize('<!-- one dash -')), ['<!-- one dash -->']);
  t.expect("tokenize('<!-- a bang --!')", () => shownTokens(P.tokenize('<!-- a bang --!')), ['<!-- a bang -->']);
  t.expect("tokenize('<!DOCTYPE\\thtml\\fx>')", () => shownTokens(P.tokenize('<!DOCTYPE\thtml\fx>')), ['<!DOCTYPE html>']);
  t.expect("tokenize('<!DOCTYPE html\\u00a0x>')", () => shownTokens(P.tokenize('<!DOCTYPE html\u00a0x>')), ['<!DOCTYPE html\u00a0x>']);
});

test("Uma tag cortada pelo fim da página some", (t, P) => {
  t.expect("tokenize('<p>a<b')", () => shownTokens(P.tokenize('<p>a<b')), ['<p>', '"a"']);
  t.expect("tokenize('<a href=\\'x.html')", () => shownTokens(P.tokenize("<a href='x.html")), []);
  t.expect("tokenize('a</')", () => shownTokens(P.tokenize('a</')), ['"a</"']);
});

test("Um < que não abre tag é texto", (t, P) => {
  t.expect("tokenize('1 < 2 and 3 <> 4')", () => shownTokens(P.tokenize('1 < 2 and 3 <> 4')), ['"1 < 2 and 3 <> 4"']);
  t.expect("tokenize('a<3 b')", () => shownTokens(P.tokenize('a<3 b')), ['"a<3 b"']);
  t.expect("tokenize('<')", () => shownTokens(P.tokenize('<')), ['"<"']);
  t.expect("tokenize('x <= y')", () => shownTokens(P.tokenize('x <= y')), ['"x <= y"']);
  t.expect("tokenize('a <é> b')", () => shownTokens(P.tokenize('a <é> b')), ['"a <é> b"']);
  t.expect("tokenize('a </é> b')", () => shownTokens(P.tokenize('a </é> b')), ['"a "', '<!--é-->', '" b"']);
});

test("Referências de caractere", (t, P) => {
  t.expect("tokenize('a &amp; b')", () => shownTokens(P.tokenize('a &amp; b')), ['"a & b"']);
  t.expect("tokenize('&lt;p&gt;')", () => shownTokens(P.tokenize('&lt;p&gt;')), ['"<p>"']);
  t.expect("tokenize('&quot;hi&quot; &apos;hi&apos;')", () => shownTokens(P.tokenize('&quot;hi&quot; &apos;hi&apos;')), ['"\\"hi\\" \'hi\'"']);
  t.expect("tokenize('&#65;&#x42;&#X43;')", () => shownTokens(P.tokenize('&#65;&#x42;&#X43;')), ['"ABC"']);
  t.expect("tokenize('&#65;;')", () => shownTokens(P.tokenize('&#65;;')), ['"A;"']);
  t.expect("tokenize('a&nbsp;b')", () => shownTokens(P.tokenize('a&nbsp;b')), ['"a b"']);
  t.expect("tokenize('&hellip; &mdash; &ndash;')", () => shownTokens(P.tokenize('&hellip; &mdash; &ndash;')), ['"… — –"']);
});

test("Referências que não são referências", (t, P) => {
  t.expect("tokenize('AT&T')", () => shownTokens(P.tokenize('AT&T')), ['"AT&T"']);
  t.expect("tokenize('AT&T #65;')", () => shownTokens(P.tokenize('AT&T #65;')), ['"AT&T #65;"']);
  t.expect("tokenize('&bogus; &')", () => shownTokens(P.tokenize('&bogus; &')), ['"&bogus; &"']);
  t.expect("tokenize('&#0; &#xD800; &#x110000;')", () => shownTokens(P.tokenize('&#0; &#xD800; &#x110000;')), ['"� � �"']);
  t.expect("tokenize('&#65 then')", () => shownTokens(P.tokenize('&#65 then')), ['"A then"']);
});

test("Sem ponto e vírgula, só os nomes antigos, e não num link", (t, P) => {
  t.expect("tokenize('&copy 2026')", () => shownTokens(P.tokenize('&copy 2026')), ['"© 2026"']);
  t.expect("tokenize('&copyx')", () => shownTokens(P.tokenize('&copyx')), ['"©x"']);
  t.expect("tokenize('&amp &lt &gt')", () => shownTokens(P.tokenize('&amp &lt &gt')), ['"& < >"']);
  t.expect("tokenize('&mdash &hellip')", () => shownTokens(P.tokenize('&mdash &hellip')), ['"&mdash &hellip"']);
  t.expect("tokenize('<a href=\"?a=1&copy=2\">')", () => shownTokens(P.tokenize('<a href="?a=1&copy=2">')), ['<a href="?a=1&copy=2">']);
  t.expect("tokenize('<a href=\"?a=1&copy 2\">')", () => shownTokens(P.tokenize('<a href="?a=1&copy 2">')), ['<a href="?a=1© 2">']);
  t.expect("tokenize('<a title=\"&amp;&lt\">')", () => shownTokens(P.tokenize('<a title="&amp;&lt">')), ['<a title="&<">']);
  t.expect("tokenize('<a href=\"?a=1&copyb\">')", () => shownTokens(P.tokenize('<a href="?a=1&copyb">')), ['<a href="?a=1&copyb">']);
  t.expect("tokenize('<a href=\"?a=1&copy2\">')", () => shownTokens(P.tokenize('<a href="?a=1&copy2">')), ['<a href="?a=1&copy2">']);
  t.expect("tokenize('<a href=\"?a=1&copy;2\">')", () => shownTokens(P.tokenize('<a href="?a=1&copy;2">')), ['<a href="?a=1©2">']);
});

test("Style e script guardam texto bruto", (t, P) => {
  t.expect("tokenize('<style>p > b { color: red }</style>')", () => shownTokens(P.tokenize('<style>p > b { color: red }</style>')), ['<style>', '"p > b { color: red }"', '</style>']);
  t.expect("tokenize('<script>if (a < b && c) x()</script>')", () => shownTokens(P.tokenize('<script>if (a < b && c) x()</script>')), ['<script>', '"if (a < b && c) x()"', '</script>']);
  t.expect("tokenize('<style>a &amp; b</STYLE>')", () => shownTokens(P.tokenize('<style>a &amp; b</STYLE>')), ['<style>', '"a &amp; b"', '</style>']);
  t.expect("tokenize('<style></style >x')", () => shownTokens(P.tokenize('<style></style >x')), ['<style>', '</style>', '"x"']);
  t.expect("tokenize('<style>never closed')", () => shownTokens(P.tokenize('<style>never closed')), ['<style>', '"never closed"']);
  t.expect("tokenize('<script>a = \"<p>&amp;\"</script>')", () => shownTokens(P.tokenize('<script>a = "<p>&amp;"</script>')), ['<script>', '"a = \\"<p>&amp;\\""', '</script>']);
  t.expect("tokenize('<style>a</stylex>b</style>c')", () => shownTokens(P.tokenize('<style>a</stylex>b</style>c')), ['<style>', '"a</stylex>b"', '</style>', '"c"']);
  t.expect("tokenize('<style>a</style x>b')", () => shownTokens(P.tokenize('<style>a</style x>b')), ['<style>', '"a"', '</style>', '"b"']);
  t.expect("tokenize('<style>a</style\\u00a0>b</style>c')", () => shownTokens(P.tokenize('<style>a</style\u00a0>b</style>c')), ['<style>', '"a</style\u00a0>b"', '</style>', '"c"']);
});

test("Title e textarea decodificam referências, mas não guardam tags", (t, P) => {
  t.expect("tokenize('<title>a <b> &amp; c</title>')", () => shownTokens(P.tokenize('<title>a <b> &amp; c</title>')), ['<title>', '"a <b> & c"', '</title>']);
  t.expect("tokenize('<textarea><p>&lt;</textarea>')", () => shownTokens(P.tokenize('<textarea><p>&lt;</textarea>')), ['<textarea>', '"<p><"', '</textarea>']);
  t.expect("tokenize('<title>a</titles>b</title>c')", () => shownTokens(P.tokenize('<title>a</titles>b</title>c')), ['<title>', '"a</titles>b"', '</title>', '"c"']);
});

test("Os fins de linha viram \\n", (t, P) => {
  t.expect("tokenize('a\\r\\nb')", () => shownTokens(P.tokenize('a\r\nb')), ['"a\\nb"']);
  t.expect("tokenize('a\\rb')", () => shownTokens(P.tokenize('a\rb')), ['"a\\nb"']);
  t.expect("tokenize('<p\\r\\nid=x>\\r\\n')", () => shownTokens(P.tokenize('<p\r\nid=x>\r\n')), ['<p id="x">', '"\\n"']);
});

test("Os testes de tokenizador do html5lib", (t, P) => {
  checkTokenSuite(t, P, n => `os ${n} casos do html5lib`);
});
