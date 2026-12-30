// Tests of the CSS parser. A token is shown as its type and value ("ident color", "hash fff id",
// "dimension 12 px"), and a rule on one line, as its selector and declarations.

test("Names, numbers and units", (t, P) => {
  t.expect("tokenizeCSS('color: red')", () => shownCSSTokens(P.tokenizeCSS('color: red')), ['ident color', 'colon', 'whitespace', 'ident red']);
  t.expect("tokenizeCSS('margin: 12px 1.5em 50% 0')", () => shownCSSTokens(P.tokenizeCSS('margin: 12px 1.5em 50% 0')), ['ident margin', 'colon', 'whitespace', 'dimension 12 px', 'whitespace', 'dimension 1.5 em', 'whitespace', 'percentage 50', 'whitespace', 'number 0']);
  t.expect("tokenizeCSS('-webkit-box .5em -3px +2')", () => shownCSSTokens(P.tokenizeCSS('-webkit-box .5em -3px +2')), ['ident -webkit-box', 'whitespace', 'dimension 0.5 em', 'whitespace', 'dimension -3 px', 'whitespace', 'number 2']);
  t.expect("tokenizeCSS('font-family: Georgia, serif')", () => shownCSSTokens(P.tokenizeCSS('font-family: Georgia, serif')), ['ident font-family', 'colon', 'whitespace', 'ident Georgia', 'comma', 'whitespace', 'ident serif']);
  t.expect("tokenizeCSS('_a água --x')", () => shownCSSTokens(P.tokenizeCSS('_a água --x')), ['ident _a', 'whitespace', 'ident água', 'whitespace', 'ident --x']);
  t.expect("tokenizeCSS('+.5 -.5em 12-3')", () => shownCSSTokens(P.tokenizeCSS('+.5 -.5em 12-3')), ['number 0.5', 'whitespace', 'dimension -0.5 em', 'whitespace', 'number 12', 'number -3']);
  t.expect("tokenizeCSS('a  \\n\\tb')", () => shownCSSTokens(P.tokenizeCSS('a  \n\tb')), ['ident a', 'whitespace', 'ident b']);
  t.expect("tokenizeCSS('中 😀')", () => shownCSSTokens(P.tokenizeCSS('中 😀')), ['ident 中', 'whitespace', 'ident 😀']);
  t.expect("tokenizeCSS('12. 50 % 2-x')", () => shownCSSTokens(P.tokenizeCSS('12. 50 % 2-x')), ['number 12', 'delim .', 'whitespace', 'number 50', 'whitespace', 'delim %', 'whitespace', 'dimension 2 -x']);
});

test("Hashes, and when a hash is an id", (t, P) => {
  t.expect("tokenizeCSS('#fff')", () => shownCSSTokens(P.tokenizeCSS('#fff')), ['hash fff id']);
  t.expect("tokenizeCSS('#a1b2')", () => shownCSSTokens(P.tokenizeCSS('#a1b2')), ['hash a1b2 id']);
  t.expect("tokenizeCSS('#1a')", () => shownCSSTokens(P.tokenizeCSS('#1a')), ['hash 1a']);
  t.expect("tokenizeCSS('#-x')", () => shownCSSTokens(P.tokenizeCSS('#-x')), ['hash -x id']);
  t.expect("tokenizeCSS('# p')", () => shownCSSTokens(P.tokenizeCSS('# p')), ['delim #', 'whitespace', 'ident p']);
  t.expect("tokenizeCSS('p #')", () => shownCSSTokens(P.tokenizeCSS('p #')), ['ident p', 'whitespace', 'delim #']);
  t.expect("tokenizeCSS('#Main')", () => shownCSSTokens(P.tokenizeCSS('#Main')), ['hash Main id']);
});

test("Strings and comments", (t, P) => {
  t.expect("tokenizeCSS('\"a b\" \\'c\\'')", () => shownCSSTokens(P.tokenizeCSS('"a b" \'c\'')), ['string "a b"', 'whitespace', 'string "c"']);
  t.expect("tokenizeCSS('content: \"x;y\"')", () => shownCSSTokens(P.tokenizeCSS('content: "x;y"')), ['ident content', 'colon', 'whitespace', 'string "x;y"']);
  t.expect("tokenizeCSS('/* note */p')", () => shownCSSTokens(P.tokenizeCSS('/* note */p')), ['ident p']);
  t.expect("tokenizeCSS('a/* x */b')", () => shownCSSTokens(P.tokenizeCSS('a/* x */b')), ['ident a', 'ident b']);
  t.expect("tokenizeCSS('/*/ x */p')", () => shownCSSTokens(P.tokenizeCSS('/*/ x */p')), ['ident p']);
  t.expect("tokenizeCSS('\"open')", () => shownCSSTokens(P.tokenizeCSS('"open')), ['string "open"']);
  t.expect("tokenizeCSS('p /* never closed')", () => shownCSSTokens(P.tokenizeCSS('p /* never closed')), ['ident p', 'whitespace']);
  t.expect("tokenizeCSS('\"a\\nb')", () => shownCSSTokens(P.tokenizeCSS('"a\nb')), ['string "a"', 'whitespace', 'ident b']);
  t.expect("tokenizeCSS('\" a \"')", () => shownCSSTokens(P.tokenizeCSS('" a "')), ['string " a "']);
});

test("Brackets, punctuation and the rest", (t, P) => {
  t.expect("tokenizeCSS('p > b { }')", () => shownCSSTokens(P.tokenizeCSS('p > b { }')), ['ident p', 'whitespace', 'delim >', 'whitespace', 'ident b', 'whitespace', '{', 'whitespace', '}']);
  t.expect("tokenizeCSS('rgb(1, 2, 3)')", () => shownCSSTokens(P.tokenizeCSS('rgb(1, 2, 3)')), ['function rgb', 'number 1', 'comma', 'whitespace', 'number 2', 'comma', 'whitespace', 'number 3', ')']);
  t.expect("tokenizeCSS('@media screen')", () => shownCSSTokens(P.tokenizeCSS('@media screen')), ['at-keyword media', 'whitespace', 'ident screen']);
  t.expect("tokenizeCSS('a + b ~ c')", () => shownCSSTokens(P.tokenizeCSS('a + b ~ c')), ['ident a', 'whitespace', 'delim +', 'whitespace', 'ident b', 'whitespace', 'delim ~', 'whitespace', 'ident c']);
  t.expect("tokenizeCSS('h1+.note h1+h2')", () => shownCSSTokens(P.tokenizeCSS('h1+.note h1+h2')), ['ident h1', 'delim +', 'delim .', 'ident note', 'whitespace', 'ident h1', 'delim +', 'ident h2']);
  t.expect("tokenizeCSS('[x]')", () => shownCSSTokens(P.tokenizeCSS('[x]')), ['[', 'ident x', ']']);
  t.expect("tokenizeCSS('@ x @1')", () => shownCSSTokens(P.tokenizeCSS('@ x @1')), ['delim @', 'whitespace', 'ident x', 'whitespace', 'delim @', 'number 1']);
  t.expect("tokenizeCSS('a (b)')", () => shownCSSTokens(P.tokenizeCSS('a (b)')), ['ident a', 'whitespace', '(', 'ident b', ')']);
});

test("\\r\\n, a lone \\r and \\f become \\n", (t, P) => {
  t.expect("tokenizeCSS('a\\r\\nb\\rc\\fd')", () => shownCSSTokens(P.tokenizeCSS('a\r\nb\rc\fd')), ['ident a', 'whitespace', 'ident b', 'whitespace', 'ident c', 'whitespace', 'ident d']);
  t.expect("tokenizeCSS('\"a\\rb')", () => shownCSSTokens(P.tokenizeCSS('"a\rb')), ['string "a"', 'whitespace', 'ident b']);
});

test("Rules and declarations", (t, P) => {
  t.expect("parseStylesheet('p { color: red }')", () => shownRules(P.parseStylesheet('p { color: red }')), ['p { color: red }']);
  t.expect("parseStylesheet('h1, h2 { margin: 0; padding: 4px }')", () => shownRules(P.parseStylesheet('h1, h2 { margin: 0; padding: 4px }')), ['h1, h2 { margin: 0; padding: 4px }']);
  t.expect("the preludes in parseStylesheet('a{} b{} @import \"x.css\"; i{}')", () => P.parseStylesheet('a{} b{} @import "x.css"; i{}').map(r => r.prelude), [[{ type: 'ident', value: 'a' }], [{ type: 'ident', value: 'b' }], [{ type: 'ident', value: 'i' }]]);
  t.expect("parseStylesheet('P { COLOR: Red }')", () => shownRules(P.parseStylesheet('P { COLOR: Red }')), ['P { color: Red }']);
  t.expect("parseStylesheet('p{color:red;;margin:0;}')", () => shownRules(P.parseStylesheet('p{color:red;;margin:0;}')), ['p { color: red; margin: 0 }']);
  t.expect("parseStylesheet('  \\n')", () => shownRules(P.parseStylesheet('  \n')), []);
  t.expect("parseStylesheet('p { color : red }')", () => shownRules(P.parseStylesheet('p { color : red }')), ['p { color: red }']);
  t.expect("parseStylesheet('p { color:  red  ; }')[0].declarations", () => P.parseStylesheet('p { color:  red  ; }')[0].declarations, [{ name: 'color', value: [{ type: 'ident', value: 'red' }], important: false }]);
  t.expect("parseStylesheet('p { color: red; color: blue }')", () => shownRules(P.parseStylesheet('p { color: red; color: blue }')), ['p { color: red; color: blue }']);
});

test("!important at the end of a value", (t, P) => {
  t.expect("parseStylesheet('p { color: red !important }')", () => shownRules(P.parseStylesheet('p { color: red !important }')), ['p { color: red !important }']);
  t.expect("parseStylesheet('p { color: red ! IMPORTANT }')", () => shownRules(P.parseStylesheet('p { color: red ! IMPORTANT }')), ['p { color: red !important }']);
  t.expect("parseStylesheet('p { color: red !importantx }')", () => shownRules(P.parseStylesheet('p { color: red !importantx }')), ['p { color: red !importantx }']);
  t.expect("parseStylesheet('p { color: red important }')", () => shownRules(P.parseStylesheet('p { color: red important }')), ['p { color: red important }']);
  t.expect("the important flags in parseStylesheet('p { color: red !important } b { color: red important } i { color: red ? important }')", () => P.parseStylesheet('p { color: red !important } b { color: red important } i { color: red ? important }').map(r => r.declarations[0].important), [true, false, false]);
  t.expect("parseStylesheet('p { color: red !important }')[0].declarations", () => P.parseStylesheet('p { color: red !important }')[0].declarations, [{ name: 'color', value: [{ type: 'ident', value: 'red' }], important: true }]);
  t.expect("parseStylesheet('p { margin: 0 !important; color: blue }')", () => shownRules(P.parseStylesheet('p { margin: 0 !important; color: blue }')), ['p { margin: 0 !important; color: blue }']);
  t.expect("parseStylesheet('p { color: !important; margin: 0 }')", () => shownRules(P.parseStylesheet('p { color: !important; margin: 0 }')), ['p { margin: 0 }']);
  t.expect("parseStylesheet('p { color: red !important blue }')[0].declarations[0].important", () => P.parseStylesheet('p { color: red !important blue }')[0].declarations[0].important, false);
});

test("A broken declaration is dropped, and the rest stays", (t, P) => {
  t.expect("parseStylesheet('p { color red; margin: 0 }')", () => shownRules(P.parseStylesheet('p { color red; margin: 0 }')), ['p { margin: 0 }']);
  t.expect("parseStylesheet('p { color red blue; margin: 0 }')", () => shownRules(P.parseStylesheet('p { color red blue; margin: 0 }')), ['p { margin: 0 }']);
  t.expect("parseStylesheet('p { : x; 1px: y; color: navy }')", () => shownRules(P.parseStylesheet('p { : x; 1px: y; color: navy }')), ['p { color: navy }']);
  t.expect("parseStylesheet('p { color: ; margin: 0 }')", () => shownRules(P.parseStylesheet('p { color: ; margin: 0 }')), ['p { margin: 0 }']);
  t.expect("parseStylesheet('p { color: rgb(1; 2); margin: 0 }')", () => shownRules(P.parseStylesheet('p { color: rgb(1; 2); margin: 0 }')), ['p { color: rgb(1; 2); margin: 0 }']);
  t.expect("the names in parseStylesheet('p { color: rgb(1; 2); x: [a; b: c]; margin: 0 }')[0].declarations", () => P.parseStylesheet('p { color: rgb(1; 2); x: [a; b: c]; margin: 0 }')[0].declarations.map(d => d.name), ['color', 'x', 'margin']);
  t.expect("parseStylesheet('p { content: \"a\\n; color: red }')", () => shownRules(P.parseStylesheet('p { content: "a\n; color: red }')), ['p { content: "a"; color: red }']);
});

test("Nested delimiters are skipped as a whole", (t, P) => {
  t.expect("parseStylesheet('p { x: { a }; color: red } h1 { margin: 0 }')", () => shownRules(P.parseStylesheet('p { x: { a }; color: red } h1 { margin: 0 }')), ['p { x: { a }; color: red }', 'h1 { margin: 0 }']);
  t.expect("parseStylesheet('p { x: (a}b); color: red } h1 { margin: 0 }')", () => shownRules(P.parseStylesheet('p { x: (a}b); color: red } h1 { margin: 0 }')), ['p { x: (a}b); color: red }', 'h1 { margin: 0 }']);
  t.expect("parseStylesheet('p { color: red }} h1 { margin: 0 }')", () => shownRules(P.parseStylesheet('p { color: red }} h1 { margin: 0 }')), ['p { color: red }', '} h1 { margin: 0 }']);
  t.expect("parseStylesheet('p { x: (a]; b); color: red }')", () => shownRules(P.parseStylesheet('p { x: (a]; b); color: red }')), ['p { x: (a]; b); color: red }']);
});

test("At-rules are skipped", (t, P) => {
  t.expect("parseStylesheet('@media screen { p { color: red } } h1 { color: blue }')", () => shownRules(P.parseStylesheet('@media screen { p { color: red } } h1 { color: blue }')), ['h1 { color: blue }']);
  t.expect("parseStylesheet('@import \"x.css\"; p { margin: 0 }')", () => shownRules(P.parseStylesheet('@import "x.css"; p { margin: 0 }')), ['p { margin: 0 }']);
  t.expect("parseStylesheet('@import \"x.css\"')", () => shownRules(P.parseStylesheet('@import "x.css"')), []);
  t.expect("parseStylesheet('@font-face { font-family: X } p { }')", () => shownRules(P.parseStylesheet('@font-face { font-family: X } p { }')), ['p {}']);
  t.expect("parseStylesheet('@import url(a;b); p { margin: 0 }')", () => shownRules(P.parseStylesheet('@import url(a;b); p { margin: 0 }')), ['p { margin: 0 }']);
  t.expect("parseStylesheet('@import (a;b); p { margin: 0 }')", () => shownRules(P.parseStylesheet('@import (a;b); p { margin: 0 }')), ['p { margin: 0 }']);
});

test("The end of the sheet closes what is open", (t, P) => {
  t.expect("parseStylesheet('p { color: red')", () => shownRules(P.parseStylesheet('p { color: red')), ['p { color: red }']);
  t.expect("parseStylesheet('p { color: red } h1')", () => shownRules(P.parseStylesheet('p { color: red } h1')), ['p { color: red }']);
  t.expect("parseStylesheet('h1 { margin: 0 } p { color: blue; }')", () => shownRules(P.parseStylesheet('h1 { margin: 0 } p { color: blue; }')), ['h1 { margin: 0 }', 'p { color: blue }']);
});

test("The style of the pages WebKit drew", (t, P) => {
  checkWebKitStyles(t, P, (pages, styles) => `all ${styles} computed values on the ${pages} pages match WebKit`);
});
