// Testes de endereços e de histórico. Um endereço lido aparece parte por parte; um resolvido,
// escrito de volta como texto. A base dos endereços relativos é http://pocket.test/stories/mosaic.html.

test("Um endereço em partes", (t, P) => {
  t.expect("parseURL('http://pocket.test/stories/mosaic.html')", () => urlParts(P, 'http://pocket.test/stories/mosaic.html'), ['scheme http', 'host pocket.test', 'port null', 'path ["stories","mosaic.html"]', 'query null', 'fragment null']);
  t.expect("parseURL('HTTP://Pocket.TEST:80/a/b?x=1#top')", () => urlParts(P, 'HTTP://Pocket.TEST:80/a/b?x=1#top'), ['scheme http', 'host pocket.test', 'port null', 'path ["a","b"]', 'query "x=1"', 'fragment "top"']);
  t.expect("parseURL('https://example.com:8443')", () => urlParts(P, 'https://example.com:8443'), ['scheme https', 'host example.com', 'port 8443', 'path [""]', 'query null', 'fragment null']);
  t.expect("parseURL('  http://pocket.test/a b  ')", () => urlParts(P, '  http://pocket.test/a b  '), ['scheme http', 'host pocket.test', 'port null', 'path ["a%20b"]', 'query null', 'fragment null']);
});

test("Escrito de volta", (t, P) => {
  t.expect("serializeURL(parseURL('http://pocket.test'))", () => resolved(P, 'http://pocket.test'), 'http://pocket.test/');
  t.expect("serializeURL(parseURL('https://pocket.test:443/x/'))", () => resolved(P, 'https://pocket.test:443/x/'), 'https://pocket.test/x/');
  t.expect("serializeURL(parseURL('http://pocket.test:8080/?#'))", () => resolved(P, 'http://pocket.test:8080/?#'), 'http://pocket.test:8080/?#');
  t.expect("serializeURL(parseURL('http://pocket.test/café?q=é x#fé'))", () => resolved(P, 'http://pocket.test/café?q=é x#fé'), 'http://pocket.test/caf%C3%A9?q=%C3%A9%20x#f%C3%A9');
  t.expect("serializeURL(parseURL('http://pocket.test?x=1'))", () => resolved(P, 'http://pocket.test?x=1'), 'http://pocket.test/?x=1');
  t.expect("serializeURL(parseURL('http://pocket.test:/x'))", () => resolved(P, 'http://pocket.test:/x'), 'http://pocket.test/x');
  t.expect("serializeURL(parseURL('ht\\ttp://pocket.test/a\\nb'))", () => resolved(P, 'ht\ttp://pocket.test/a\nb'), 'http://pocket.test/ab');
  t.expect("serializeURL(parseURL('http:///pocket.test//a'))", () => resolved(P, 'http:///pocket.test//a'), 'http://pocket.test//a');
  t.expect("serializeURL(parseURL('http://pocket.test//a?x=1'))", () => resolved(P, 'http://pocket.test//a?x=1'), 'http://pocket.test//a?x=1');
  t.expect("serializeURL(parseURL('http:\\\\\\\\pocket.test\\\\a\\\\b'))", () => resolved(P, 'http:\\\\pocket.test\\a\\b'), 'http://pocket.test/a/b');
  t.expect("serializeURL(parseURL('http://pocket.test/a`{b}?c`{d}\\'e#f`{g}\\'h'))", () => resolved(P, 'http://pocket.test/a`{b}?c`{d}\'e#f`{g}\'h'), 'http://pocket.test/a%60%7Bb%7D?c`{d}%27e#f%60{g}\'h');
  t.expect("serializeURL(parseURL('http://pocket.test/€/😀'))", () => resolved(P, 'http://pocket.test/€/😀'), 'http://pocket.test/%E2%82%AC/%F0%9F%98%80');
  t.expect("serializeURL(parseURL('http://pocket.test/x^y?x^y#x^y'))", () => resolved(P, 'http://pocket.test/x^y?x^y#x^y'), 'http://pocket.test/x%5Ey?x^y#x^y');
  t.expect("serializeURL(parseURL('http://pocket.test/~ana/a+b*c'))", () => resolved(P, 'http://pocket.test/~ana/a+b*c'), 'http://pocket.test/~ana/a+b*c');
  t.expect("serializeURL(parseURL('http://pocket.test/a\\\\b?c\\\\d#e\\\\f'))", () => resolved(P, 'http://pocket.test/a\\b?c\\d#e\\f'), 'http://pocket.test/a/b?c\\d#e\\f');
  t.expect("serializeURL(parseURL('http://a_b~c.test/'))", () => resolved(P, 'http://a_b~c.test/'), 'http://a_b~c.test/');
});

test("Relativo à página", (t, P) => {
  t.expect("serializeURL(parseURL('tim.html', base))", () => resolved(P, 'tim.html', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/tim.html');
  t.expect("serializeURL(parseURL('a//b.html', base))", () => resolved(P, 'a//b.html', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/a//b.html');
  t.expect("serializeURL(parseURL('/index.html', base))", () => resolved(P, '/index.html', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/index.html');
  t.expect("serializeURL(parseURL('?page=2', base))", () => resolved(P, '?page=2', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/mosaic.html?page=2');
  t.expect("serializeURL(parseURL('tim.html?page=2', base))", () => resolved(P, 'tim.html?page=2', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/tim.html?page=2');
  t.expect("serializeURL(parseURL('#more', base))", () => resolved(P, '#more', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/mosaic.html#more');
  t.expect("serializeURL(parseURL('', base))", () => resolved(P, '', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/mosaic.html');
  t.expect("serializeURL(parseURL('//other.test/x', base))", () => resolved(P, '//other.test/x', 'http://pocket.test/stories/mosaic.html'), 'http://other.test/x');
  t.expect("serializeURL(parseURL('https://example.com/', base))", () => resolved(P, 'https://example.com/', 'http://pocket.test/stories/mosaic.html'), 'https://example.com/');
  t.expect("serializeURL(parseURL('http:page.html', base))", () => resolved(P, 'http:page.html', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/page.html');
  t.expect("serializeURL(parseURL('\\\\\\\\other.test\\\\x', base))", () => resolved(P, '\\\\other.test\\x', 'http://pocket.test/stories/mosaic.html'), 'http://other.test/x');
});

test("O que um endereço relativo herda da base", (t, P) => {
  t.expect("serializeURL(parseURL('', parseURL('http://pocket.test/a?x=1#top')))", () => resolved(P, '', 'http://pocket.test/a?x=1#top'), 'http://pocket.test/a?x=1');
  t.expect("serializeURL(parseURL('?', parseURL('http://pocket.test/a?x=1#top')))", () => resolved(P, '?', 'http://pocket.test/a?x=1#top'), 'http://pocket.test/a?');
  t.expect("serializeURL(parseURL('#', parseURL('http://pocket.test/a?x=1#top')))", () => resolved(P, '#', 'http://pocket.test/a?x=1#top'), 'http://pocket.test/a?x=1#');
  t.expect("serializeURL(parseURL('?y', parseURL('http://pocket.test/a?x=1#top')))", () => resolved(P, '?y', 'http://pocket.test/a?x=1#top'), 'http://pocket.test/a?y');
  t.expect("serializeURL(parseURL('#z', parseURL('http://pocket.test/a?x=1#top')))", () => resolved(P, '#z', 'http://pocket.test/a?x=1#top'), 'http://pocket.test/a?x=1#z');
  t.expect("serializeURL(parseURL('b', parseURL('http://pocket.test/a?x=1#top')))", () => resolved(P, 'b', 'http://pocket.test/a?x=1#top'), 'http://pocket.test/b');
  t.expect("serializeURL(parseURL('b', parseURL('http://pocket.test:8080/a')))", () => resolved(P, 'b', 'http://pocket.test:8080/a'), 'http://pocket.test:8080/b');
});

test("Pontos no caminho", (t, P) => {
  t.expect("serializeURL(parseURL('../index.html', base))", () => resolved(P, '../index.html', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/index.html');
  t.expect("serializeURL(parseURL('./a/../b.html', base))", () => resolved(P, './a/../b.html', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/b.html');
  t.expect("serializeURL(parseURL('../../../x', base))", () => resolved(P, '../../../x', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/x');
  t.expect("serializeURL(parseURL('..', base))", () => resolved(P, '..', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/');
  t.expect("serializeURL(parseURL('a/.', base))", () => resolved(P, 'a/.', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/a/');
  t.expect("serializeURL(parseURL('%2e%2E/up', base))", () => resolved(P, '%2e%2E/up', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/up');
  t.expect("serializeURL(parseURL('a/b/..', base))", () => resolved(P, 'a/b/..', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/stories/a/');
  t.expect("serializeURL(parseURL('..\\\\x', base))", () => resolved(P, '..\\x', 'http://pocket.test/stories/mosaic.html'), 'http://pocket.test/x');
});

test("O que o curso não aceita como endereço", (t, P) => {
  t.expect("serializeURL(parseURL('ftp://pocket.test/'))", () => resolved(P, 'ftp://pocket.test/'), null);
  t.expect("serializeURL(parseURL('http://'))", () => resolved(P, 'http://'), null);
  t.expect("serializeURL(parseURL('http://pocket.test:99999/'))", () => resolved(P, 'http://pocket.test:99999/'), null);
  t.expect("serializeURL(parseURL('page.html'))", () => resolved(P, 'page.html'), null);
  t.expect("serializeURL(parseURL('http://a b/'))", () => resolved(P, 'http://a b/'), null);
  t.expect("serializeURL(parseURL('http://pocket.test:65535/'))", () => resolved(P, 'http://pocket.test:65535/'), 'http://pocket.test:65535/');
  t.expect("serializeURL(parseURL('http://pocket.test:8a/'))", () => resolved(P, 'http://pocket.test:8a/'), null);
  t.expect("serializeURL(parseURL('mailto:a@b.test', base))", () => resolved(P, 'mailto:a@b.test', 'http://pocket.test/stories/mosaic.html'), null);
  t.expect("serializeURL(parseURL('http://tim@pocket.test/'))", () => resolved(P, 'http://tim@pocket.test/'), null);
  t.expect("serializeURL(parseURL('http://a[b/'))", () => resolved(P, 'http://a[b/'), null);
  t.expect("serializeURL(parseURL('http://a<b/'))", () => resolved(P, 'http://a<b/'), null);
  t.expect("serializeURL(parseURL('http://a^b/'))", () => resolved(P, 'http://a^b/'), null);
  t.expect("serializeURL(parseURL('http://a|b/'))", () => resolved(P, 'http://a|b/'), null);
  t.expect("serializeURL(parseURL('http://a%b/'))", () => resolved(P, 'http://a%b/'), null);
  t.expect("serializeURL(parseURL('web+app:x', base))", () => resolved(P, 'web+app:x', 'http://pocket.test/stories/mosaic.html'), null);
});

test("Voltar e avançar", (t, P) => {
  t.expect("History: visit a, visit b, visit c, back, back, back, forward", () => historyAfter(P, ["visit a","visit b","visit c","back","back","back","forward"]), ['visit a: a', 'visit b: b ←', 'visit c: c ←', 'back: b ← →', 'back: a →', 'back: a →', 'forward: b ← →']);
  t.expect("History: visit a, visit a, back", () => historyAfter(P, ["visit a","visit a","back"]), ['visit a: a', 'visit a: a ←', 'back: a →']);
});

test("Uma visita nova apaga o futuro", (t, P) => {
  t.expect("History: visit a, visit b, back, visit c, forward, back", () => historyAfter(P, ["visit a","visit b","back","visit c","forward","back"]), ['visit a: a', 'visit b: b ←', 'back: a →', 'visit c: c ←', 'forward: c ←', 'back: a →']);
  t.expect("History: back, forward, visit a", () => historyAfter(P, ["back","forward","visit a"]), ['back: null', 'forward: null', 'visit a: a']);
  t.expect("History: visit a, back, visit b, forward, forward", () => historyAfter(P, ["visit a","back","visit b","forward","forward"]), ['visit a: a', 'back: a', 'visit b: b ←', 'forward: b ←', 'forward: b ←']);
  t.expect("History: visit a, visit b, back, forward", () => historyAfter(P, ["visit a","visit b","back","forward"]), ['visit a: a', 'visit b: b ←', 'back: a →', 'forward: b ←']);
});

test("Os casos de endereço do WPT", (t, P) => {
  checkURLSuite(t, P, n => `os ${n} casos da suíte do WPT passam`);
});
