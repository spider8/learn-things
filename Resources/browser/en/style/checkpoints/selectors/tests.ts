// Tests of the selectors. A selector is shown with its specificity, "div > p.note (0,1,2)";
// selectIn lists, in document order, the elements of a page that a selector picks.

test("Type, class and id, with their specificity", (t, P) => {
  t.expect("parseSelectors(tokenizeCSS('p'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p'))), ['p (0,0,1)']);
  t.expect("parseSelectors(tokenizeCSS('.note'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('.note'))), ['.note (0,1,0)']);
  t.expect("parseSelectors(tokenizeCSS('#main'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('#main'))), ['#main (1,0,0)']);
  t.expect("parseSelectors(tokenizeCSS('p.note#main'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p.note#main'))), ['p#main.note (1,1,1)']);
  t.expect("parseSelectors(tokenizeCSS('P.Note'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('P.Note'))), ['p.Note (0,1,1)']);
  t.expect("parseSelectors(tokenizeCSS('*'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('*'))), ['* (0,0,0)']);
  t.expect("parseSelectors(tokenizeCSS('p.a.b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p.a.b'))), ['p.a.b (0,2,1)']);
  t.expect("parseSelectors(tokenizeCSS('#a .b p.c'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('#a .b p.c'))), ['#a .b p.c (1,2,1)']);
  t.expect("parseSelectors(tokenizeCSS('*.a'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('*.a'))), ['*.a (0,1,0)']);
  t.expect("parseSelectors(tokenizeCSS('.a.a'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('.a.a'))), ['.a.a (0,2,0)']);
});

test("Combinators: a space and >", (t, P) => {
  t.expect("parseSelectors(tokenizeCSS('div p'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('div p'))), ['div p (0,0,2)']);
  t.expect("parseSelectors(tokenizeCSS('div > p'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('div > p'))), ['div > p (0,0,2)']);
  t.expect("parseSelectors(tokenizeCSS('div>p'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('div>p'))), ['div > p (0,0,2)']);
  t.expect("parseSelectors(tokenizeCSS('ul li a'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('ul li a'))), ['ul li a (0,0,3)']);
  t.expect("parseSelectors(tokenizeCSS('div  >  p.x'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('div  >  p.x'))), ['div > p.x (0,1,2)']);
  t.expect("parseSelectors(tokenizeCSS('ul li > a'))[0].compounds.map(c => c.combinator)", () => P.parseSelectors(P.tokenizeCSS('ul li > a'))[0].compounds.map(c => c.combinator), [null, ' ', '>']);
});

test("Lists with commas", (t, P) => {
  t.expect("parseSelectors(tokenizeCSS('h1, h2'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('h1, h2'))), ['h1 (0,0,1)', 'h2 (0,0,1)']);
  t.expect("parseSelectors(tokenizeCSS('h1,h2 , .x'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('h1,h2 , .x'))), ['h1 (0,0,1)', 'h2 (0,0,1)', '.x (0,1,0)']);
  t.expect("parseSelectors(tokenizeCSS('b /* x */ , /* y */ p'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('b /* x */ , /* y */ p'))), ['b (0,0,1)', 'p (0,0,1)']);
});

test("Anything else drops the whole list", (t, P) => {
  t.expect("parseSelectors(tokenizeCSS('a:hover'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('a:hover'))), null);
  t.expect("parseSelectors(tokenizeCSS('[href]'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('[href]'))), null);
  t.expect("parseSelectors(tokenizeCSS('a + b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('a + b'))), null);
  t.expect("parseSelectors(tokenizeCSS('a+b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('a+b'))), null);
  t.expect("parseSelectors(tokenizeCSS('a ~ b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('a ~ b'))), null);
  t.expect("parseSelectors(tokenizeCSS('p >'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p >'))), null);
  t.expect("parseSelectors(tokenizeCSS('> p'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('> p'))), null);
  t.expect("parseSelectors(tokenizeCSS('h1,'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('h1,'))), null);
  t.expect("parseSelectors(tokenizeCSS('p > > b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p > > b'))), null);
  t.expect("parseSelectors(tokenizeCSS('#1a'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('#1a'))), null);
  t.expect("parseSelectors(tokenizeCSS('h1, a:hover'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('h1, a:hover'))), null);
  t.expect("parseSelectors(tokenizeCSS('.a*'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('.a*'))), null);
  t.expect("parseSelectors(tokenizeCSS('p*'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p*'))), null);
  t.expect("parseSelectors(tokenizeCSS('.a/**/b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('.a/**/b'))), null);
  t.expect("parseSelectors(tokenizeCSS('p/**/b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p/**/b'))), null);
  t.expect("parseSelectors(tokenizeCSS('p.'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p.'))), null);
  t.expect("parseSelectors(tokenizeCSS('. a'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('. a'))), null);
  t.expect("parseSelectors(tokenizeCSS(''))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS(''))), null);
  t.expect("parseSelectors(tokenizeCSS('p,,b'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('p,,b'))), null);
  t.expect("parseSelectors(tokenizeCSS('h1, a.hover'))", () => shownSelectors(P.parseSelectors(P.tokenizeCSS('h1, a.hover'))), ['h1 (0,0,1)', 'a.hover (0,1,1)']);
});

test("A compound matches one element", (t, P) => {
  const page = '<p class="a b" id=x>1</p><p class=a>2</p><div class=b>3</div>';
  t.expect("'p' in '<p class=\"a b\" id=x>1</p><p class=a>2</p><div class=b>3</div>'", () => selectIn(P, page, 'p'), ['p#x.a.b', 'p.a']);
  t.expect("'.a' in '<p class=\"a b\" id=x>1</p><p class=a>2</p><div class=b>3</div>'", () => selectIn(P, page, '.a'), ['p#x.a.b', 'p.a']);
  t.expect("'.a.b' in '<p class=\"a b\" id=x>1</p><p class=a>2</p><div class=b>3</div>'", () => selectIn(P, page, '.a.b'), ['p#x.a.b']);
  t.expect("'#x' in '<p class=\"a b\" id=x>1</p><p class=a>2</p><div class=b>3</div>'", () => selectIn(P, page, '#x'), ['p#x.a.b']);
  t.expect("'p.b' in '<p class=\"a b\" id=x>1</p><p class=a>2</p><div class=b>3</div>'", () => selectIn(P, page, 'p.b'), ['p#x.a.b']);
  t.expect("'div.b, #x' in '<p class=\"a b\" id=x>1</p><p class=a>2</p><div class=b>3</div>'", () => selectIn(P, page, 'div.b, #x'), ['p#x.a.b', 'div.b']);
});

test("A class is a whole word of the attribute, and an id the whole attribute", (t, P) => {
  const page = '<!DOCTYPE html><p class="ab c\td\ne" id=x>1</p><p class=a id=xy>2</p>';
  t.expect("'.a' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '.a'), ['p#xy.a']);
  t.expect("'.ab' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '.ab'), ['p#x.ab.c.d.e']);
  t.expect("'.c.d.e' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '.c.d.e'), ['p#x.ab.c.d.e']);
  t.expect("'#x' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '#x'), ['p#x.ab.c.d.e']);
  t.expect("'#x#x' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '#x#x'), ['p#x.ab.c.d.e']);
  t.expect("'#x#xy' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '#x#xy'), []);
  t.expect("'#X' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, '#X'), []);
  t.expect("'body > *' in '<!DOCTYPE html><p class=\"ab c\\td\\ne\" id=x>1</p><p class=a id=xy>2</p>'", () => selectIn(P, page, 'body > *'), ['p#x.ab.c.d.e', 'p#xy.a']);
  t.expect("'.a' in '<!DOCTYPE html><p class=\"a\\fb\">1</p><p class=\"a\\u00a0b\">2</p>'", () => selectIn(P, '<!DOCTYPE html><p class="a\fb">1</p><p class="a\u00a0b">2</p>', '.a'), ['p.a.b']);
});

test("Descendant and child", (t, P) => {
  const page = '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>';
  t.expect("'div p' in '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>'", () => selectIn(P, page, 'div p'), ['p#p1']);
  t.expect("'div > p' in '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>'", () => selectIn(P, page, 'div > p'), ['p#p1']);
  t.expect("'div span' in '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>'", () => selectIn(P, page, 'div span'), ['span#s1']);
  t.expect("'div > span' in '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>'", () => selectIn(P, page, 'div > span'), []);
  t.expect("'body > p' in '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>'", () => selectIn(P, page, 'body > p'), ['p#p2']);
  t.expect("'p > span' in '<div class=a><p id=p1>1<span id=s1>x</span></p></div><p id=p2>2<span id=s2>y</span></p>'", () => selectIn(P, page, 'p > span'), ['span#s1', 'span#s2']);
});

test("A descendant combinator tries every ancestor", (t, P) => {
  const page = '<section class=a><div><div><span id=s>x</span></div></div></section>';
  t.expect("'.a > div span' in '<section class=a><div><div><span id=s>x</span></div></div></section>'", () => selectIn(P, page, '.a > div span'), ['span#s']);
  t.expect("'.a > div > span' in '<section class=a><div><div><span id=s>x</span></div></div></section>'", () => selectIn(P, page, '.a > div > span'), []);
  t.expect("'.a div div span' in '<section class=a><div><div><span id=s>x</span></div></div></section>'", () => selectIn(P, page, '.a div div span'), ['span#s']);
  t.expect("'section > span' in '<section class=a><div><div><span id=s>x</span></div></div></section>'", () => selectIn(P, page, 'section > span'), []);
  t.expect("'div > div > span' in '<section class=a><div><div><span id=s>x</span></div></div></section>'", () => selectIn(P, page, 'div > div > span'), ['span#s']);
});

test('An element is not its own ancestor, and the page is not an element', (t, P) => {
  const page = '<div class=a><div class="a b" id=x>1</div></div>';
  t.expect("'div div' in '<div class=a><div class=\"a b\" id=x>1</div></div>'", () => selectIn(P, page, 'div div'), ['div#x.a.b']);
  t.expect("'.a .b' in '<div class=a><div class=\"a b\" id=x>1</div></div>'", () => selectIn(P, page, '.a .b'), ['div#x.a.b']);
  t.expect("'.b .a' in '<div class=a><div class=\"a b\" id=x>1</div></div>'", () => selectIn(P, page, '.b .a'), []);
  t.expect("'* > html' in '<div class=a><div class=\"a b\" id=x>1</div></div>'", () => selectIn(P, page, '* > html'), []);
  t.expect("'* html' in '<div class=a><div class=\"a b\" id=x>1</div></div>'", () => selectIn(P, page, '* html'), []);
});

test("Tags ignore case, classes do not", (t, P) => {
  const page = '<!DOCTYPE html><p class=Note>1</p><P CLASS=note>2</P>';
  t.expect("'P' in '<!DOCTYPE html><p class=Note>1</p><P CLASS=note>2</P>'", () => selectIn(P, page, 'P'), ['p.Note', 'p.note']);
  t.expect("'.note' in '<!DOCTYPE html><p class=Note>1</p><P CLASS=note>2</P>'", () => selectIn(P, page, '.note'), ['p.note']);
  t.expect("'.Note' in '<!DOCTYPE html><p class=Note>1</p><P CLASS=note>2</P>'", () => selectIn(P, page, '.Note'), ['p.Note']);
});

test("The style of the pages WebKit drew", (t, P) => {
  checkWebKitStyles(t, P, (pages, styles) => `all ${styles} computed values on the ${pages} pages match WebKit`);
});
