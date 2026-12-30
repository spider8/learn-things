// Testes da árvore. A árvore aparece com um nó por linha e dois espaços por nível: <p> para um
// elemento, os atributos embaixo dele, o texto entre aspas (uma quebra de linha nele aparece
// como \n) e <!-- comentários -->.

test("Sem html, head e body, a árvore os cria", (t, P) => {
  t.expect("buildTree(tokenize(''))", () => shownTree(P.buildTree(P.tokenize(''))), ['<html>', '  <head>', '  <body>']);
  t.expect("buildTree(tokenize('Hello'))", () => shownTree(P.buildTree(P.tokenize('Hello'))), ['<html>', '  <head>', '  <body>', '    "Hello"']);
  t.expect("buildTree(tokenize('<p>Hi'))", () => shownTree(P.buildTree(P.tokenize('<p>Hi'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "Hi"']);
  t.expect("buildTree(tokenize('<!DOCTYPE html><html><head></head><body></body></html>'))", () => shownTree(P.buildTree(P.tokenize('<!DOCTYPE html><html><head></head><body></body></html>'))), ['<html>', '  <head>', '  <body>']);
  t.expect("buildTree(tokenize('<html><p>x'))", () => shownTree(P.buildTree(P.tokenize('<html><p>x'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<head lang=en><title>t</title></head><body id=b>x'))", () => shownTree(P.buildTree(P.tokenize('<head lang=en><title>t</title></head><body id=b>x'))), ['<html>', '  <head>', '    lang="en"', '    <title>', '      "t"', '  <body>', '    id="b"', '    "x"']);
  t.expect("buildTree(tokenize('<html>\\n  <p>x'))", () => shownTree(P.buildTree(P.tokenize('<html>\n  <p>x'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<html>\\n x'))", () => shownTree(P.buildTree(P.tokenize('<html>\n x'))), ['<html>', '  <head>', '  <body>', '    "x"']);
  t.expect("buildTree(tokenize('\\u00a0a'))", () => shownTree(P.buildTree(P.tokenize('\u00a0a'))), ['<html>', '  <head>', '  <body>', '    "\u00a0a"']);
});

test('Um segundo html só acrescenta os atributos que faltam ao primeiro', (t, P) => {
  t.expect("buildTree(tokenize('<html lang=en><html lang=pt id=x>a'))", () => shownTree(P.buildTree(P.tokenize('<html lang=en><html lang=pt id=x>a'))), ['<html>', '  id="x"', '  lang="en"', '  <head>', '  <body>', '    "a"']);
  t.expect("buildTree(tokenize('<html lang=en><p>a<html lang=pt id=x>b'))", () => shownTree(P.buildTree(P.tokenize('<html lang=en><p>a<html lang=pt id=x>b'))), ['<html>', '  id="x"', '  lang="en"', '  <head>', '  <body>', '    <p>', '      "ab"']);
  t.expect("buildTree(tokenize('<html lang><p>a<html lang=pt>b'))", () => shownTree(P.buildTree(P.tokenize('<html lang><p>a<html lang=pt>b'))), ['<html>', '  lang=""', '  <head>', '  <body>', '    <p>', '      "ab"']);
  t.expect("buildTree(tokenize('<body id=x><p>a<body id=y class=c>b'))", () => shownTree(P.buildTree(P.tokenize('<body id=x><p>a<body id=y class=c>b'))), ['<html>', '  <head>', '  <body>', '    class="c"', '    id="x"', '    <p>', '      "ab"']);
  t.expect("buildTree(tokenize('<head id=x></head><p>a<head class=c>b'))", () => shownTree(P.buildTree(P.tokenize('<head id=x></head><p>a<head class=c>b'))), ['<html>', '  <head>', '    id="x"', '  <body>', '    <p>', '      "ab"']);
});

test("Elementos de head vão para o head até chegar outra coisa", (t, P) => {
  t.expect("buildTree(tokenize('<meta charset=utf-8><title>T</title><style>p {}</style>x'))", () => shownTree(P.buildTree(P.tokenize('<meta charset=utf-8><title>T</title><style>p {}</style>x'))), ['<html>', '  <head>', '    <meta>', '      charset="utf-8"', '    <title>', '      "T"', '    <style>', '      "p {}"', '  <body>', '    "x"']);
  t.expect("buildTree(tokenize('<link rel=a>\\n<p>x'))", () => shownTree(P.buildTree(P.tokenize('<link rel=a>\n<p>x'))), ['<html>', '  <head>', '    <link>', '      rel="a"', '    "\\n"', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<title>a</title>\\n  <p>b'))", () => shownTree(P.buildTree(P.tokenize('<title>a</title>\n  <p>b'))), ['<html>', '  <head>', '    <title>', '      "a"', '    "\\n  "', '  <body>', '    <p>', '      "b"']);
  t.expect("buildTree(tokenize('<p>x<style>b {}</style>'))", () => shownTree(P.buildTree(P.tokenize('<p>x<style>b {}</style>'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"', '      <style>', '        "b {}"']);
  t.expect("buildTree(tokenize('<head></head><title>late</title><p>x'))", () => shownTree(P.buildTree(P.tokenize('<head></head><title>late</title><p>x'))), ['<html>', '  <head>', '    <title>', '      "late"', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<head></head>\\n<p>x'))", () => shownTree(P.buildTree(P.tokenize('<head></head>\n<p>x'))), ['<html>', '  <head>', '  "\\n"', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<head><head>\\n<title>t</title>'))", () => shownTree(P.buildTree(P.tokenize('<head><head>\n<title>t</title>'))), ['<html>', '  <head>', '    "\\n"', '    <title>', '      "t"', '  <body>']);
  t.expect("buildTree(tokenize('<head></p>\\n<title>t</title>'))", () => shownTree(P.buildTree(P.tokenize('<head></p>\n<title>t</title>'))), ['<html>', '  <head>', '    "\\n"', '    <title>', '      "t"', '  <body>']);
  t.expect("buildTree(tokenize('<title>t</title><!DOCTYPE html>\\n<p>x'))", () => shownTree(P.buildTree(P.tokenize('<title>t</title><!DOCTYPE html>\n<p>x'))), ['<html>', '  <head>', '    <title>', '      "t"', '    "\\n"', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<head></head><head>\\n<p>x'))", () => shownTree(P.buildTree(P.tokenize('<head></head><head>\n<p>x'))), ['<html>', '  <head>', '  "\\n"', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<head></head><!DOCTYPE html>\\n<p>x'))", () => shownTree(P.buildTree(P.tokenize('<head></head><!DOCTYPE html>\n<p>x'))), ['<html>', '  <head>', '  "\\n"', '  <body>', '    <p>', '      "x"']);
});

test("Um bloco fecha um p aberto", (t, P) => {
  t.expect("buildTree(tokenize('<p>one<p>two'))", () => shownTree(P.buildTree(P.tokenize('<p>one<p>two'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "one"', '    <p>', '      "two"']);
  t.expect("buildTree(tokenize('<p>a<div>b</div>c'))", () => shownTree(P.buildTree(P.tokenize('<p>a<div>b</div>c'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '    <div>', '      "b"', '    "c"']);
  t.expect("buildTree(tokenize('<p>a<h1>t</h1>'))", () => shownTree(P.buildTree(P.tokenize('<p>a<h1>t</h1>'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '    <h1>', '      "t"']);
  t.expect("buildTree(tokenize('<p>a<ul><li>x</ul>'))", () => shownTree(P.buildTree(P.tokenize('<p>a<ul><li>x</ul>'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '    <ul>', '      <li>', '        "x"']);
  t.expect("buildTree(tokenize('<p>a<span>b<div>c'))", () => shownTree(P.buildTree(P.tokenize('<p>a<span>b<div>c'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '      <span>', '        "b"', '    <div>', '      "c"']);
  t.expect("buildTree(tokenize('<p>a<li>b'))", () => shownTree(P.buildTree(P.tokenize('<p>a<li>b'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '    <li>', '      "b"']);
  t.expect("buildTree(tokenize('<p>a<span>b<li>c'))", () => shownTree(P.buildTree(P.tokenize('<p>a<span>b<li>c'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '      <span>', '        "b"', '    <li>', '      "c"']);
});

test("Um li novo fecha o aberto, mas não o de uma lista de fora", (t, P) => {
  t.expect("buildTree(tokenize('<ul><li>a<li>b</ul>'))", () => shownTree(P.buildTree(P.tokenize('<ul><li>a<li>b</ul>'))), ['<html>', '  <head>', '  <body>', '    <ul>', '      <li>', '        "a"', '      <li>', '        "b"']);
  t.expect("buildTree(tokenize('<ul><li>a<ul><li>b<li>c</ul><li>d</ul>'))", () => shownTree(P.buildTree(P.tokenize('<ul><li>a<ul><li>b<li>c</ul><li>d</ul>'))), ['<html>', '  <head>', '  <body>', '    <ul>', '      <li>', '        "a"', '        <ul>', '          <li>', '            "b"', '          <li>', '            "c"', '      <li>', '        "d"']);
  t.expect("buildTree(tokenize('<ol><li><p>a<li>b</ol>'))", () => shownTree(P.buildTree(P.tokenize('<ol><li><p>a<li>b</ol>'))), ['<html>', '  <head>', '  <body>', '    <ol>', '      <li>', '        <p>', '          "a"', '      <li>', '        "b"']);
  t.expect("buildTree(tokenize('<li>a<div><li>b'))", () => shownTree(P.buildTree(P.tokenize('<li>a<div><li>b'))), ['<html>', '  <head>', '  <body>', '    <li>', '      "a"', '      <div>', '    <li>', '      "b"']);
  t.expect("buildTree(tokenize('<li>a<section><li>b'))", () => shownTree(P.buildTree(P.tokenize('<li>a<section><li>b'))), ['<html>', '  <head>', '  <body>', '    <li>', '      "a"', '      <section>', '        <li>', '          "b"']);
  t.expect("buildTree(tokenize('<ul><li>a<ul></li><li>b</ul></ul>'))", () => shownTree(P.buildTree(P.tokenize('<ul><li>a<ul></li><li>b</ul></ul>'))), ['<html>', '  <head>', '  <body>', '    <ul>', '      <li>', '        "a"', '        <ul>', '          <li>', '            "b"']);
  t.expect("buildTree(tokenize('<ul><li><address>a<li>b</ul>'))", () => shownTree(P.buildTree(P.tokenize('<ul><li><address>a<li>b</ul>'))), ['<html>', '  <head>', '  <body>', '    <ul>', '      <li>', '        <address>', '          "a"', '      <li>', '        "b"']);
});

test("Elementos vazios não têm filhos", (t, P) => {
  t.expect("buildTree(tokenize('<p>a<br>b<hr>c'))", () => shownTree(P.buildTree(P.tokenize('<p>a<br>b<hr>c'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '      <br>', '      "b"', '    <hr>', '    "c"']);
  t.expect("buildTree(tokenize('<img src=x.png>text'))", () => shownTree(P.buildTree(P.tokenize('<img src=x.png>text'))), ['<html>', '  <head>', '  <body>', '    <img>', '      src="x.png"', '    "text"']);
  t.expect("buildTree(tokenize('<p>a<br/>b'))", () => shownTree(P.buildTree(P.tokenize('<p>a<br/>b'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '      <br>', '      "b"']);
  t.expect("buildTree(tokenize('<meta name=x><p>a'))", () => shownTree(P.buildTree(P.tokenize('<meta name=x><p>a'))), ['<html>', '  <head>', '    <meta>', '      name="x"', '  <body>', '    <p>', '      "a"']);
});

test("Tags de fim fecham o que está aberto, e as outras são ignoradas", (t, P) => {
  t.expect("buildTree(tokenize('</div>x</span>'))", () => shownTree(P.buildTree(P.tokenize('</div>x</span>'))), ['<html>', '  <head>', '  <body>', '    "x"']);
  t.expect("buildTree(tokenize('<div>a</span>b</div>'))", () => shownTree(P.buildTree(P.tokenize('<div>a</span>b</div>'))), ['<html>', '  <head>', '  <body>', '    <div>', '      "ab"']);
  t.expect("buildTree(tokenize('<div><span>a</div>b'))", () => shownTree(P.buildTree(P.tokenize('<div><span>a</div>b'))), ['<html>', '  <head>', '  <body>', '    <div>', '      <span>', '        "a"', '    "b"']);
  t.expect("buildTree(tokenize('<section><p>a<span>b</section>c'))", () => shownTree(P.buildTree(P.tokenize('<section><p>a<span>b</section>c'))), ['<html>', '  <head>', '  <body>', '    <section>', '      <p>', '        "a"', '        <span>', '          "b"', '    "c"']);
  t.expect("buildTree(tokenize('<span>a<div>b</span>c'))", () => shownTree(P.buildTree(P.tokenize('<span>a<div>b</span>c'))), ['<html>', '  <head>', '  <body>', '    <span>', '      "a"', '      <div>', '        "bc"']);
  t.expect("buildTree(tokenize('<span>a</div>b'))", () => shownTree(P.buildTree(P.tokenize('<span>a</div>b'))), ['<html>', '  <head>', '  <body>', '    <span>', '      "ab"']);
  t.expect("buildTree(tokenize('<div>a</li>b</h3>c'))", () => shownTree(P.buildTree(P.tokenize('<div>a</li>b</h3>c'))), ['<html>', '  <head>', '  <body>', '    <div>', '      "abc"']);
  t.expect("buildTree(tokenize('<div>a<!DOCTYPE div>b'))", () => shownTree(P.buildTree(P.tokenize('<div>a<!DOCTYPE div>b'))), ['<html>', '  <head>', '  <body>', '    <div>', '      "ab"']);
  t.expect("buildTree(tokenize('<span>a<li>b</span>c'))", () => shownTree(P.buildTree(P.tokenize('<span>a<li>b</span>c'))), ['<html>', '  <head>', '  <body>', '    <span>', '      "a"', '      <li>', '        "bc"']);
  t.expect("buildTree(tokenize('<p>a<head>b'))", () => shownTree(P.buildTree(P.tokenize('<p>a<head>b'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "ab"']);
});

test("Títulos, </p> e </br>", (t, P) => {
  t.expect("buildTree(tokenize('<h1>a<h2>b'))", () => shownTree(P.buildTree(P.tokenize('<h1>a<h2>b'))), ['<html>', '  <head>', '  <body>', '    <h1>', '      "a"', '    <h2>', '      "b"']);
  t.expect("buildTree(tokenize('<h1>a</h2>b'))", () => shownTree(P.buildTree(P.tokenize('<h1>a</h2>b'))), ['<html>', '  <head>', '  <body>', '    <h1>', '      "a"', '    "b"']);
  t.expect("buildTree(tokenize('<p>a</p></p>b'))", () => shownTree(P.buildTree(P.tokenize('<p>a</p></p>b'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '    <p>', '    "b"']);
  t.expect("buildTree(tokenize('</p>x'))", () => shownTree(P.buildTree(P.tokenize('</p>x'))), ['<html>', '  <head>', '  <body>', '    "x"']);
  t.expect("buildTree(tokenize('</br>x'))", () => shownTree(P.buildTree(P.tokenize('</br>x'))), ['<html>', '  <head>', '  <body>', '    <br>', '    "x"']);
  t.expect("buildTree(tokenize('<p>a<span>b</p>c'))", () => shownTree(P.buildTree(P.tokenize('<p>a<span>b</p>c'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '      <span>', '        "b"', '    "c"']);
});

test("Comentários e o espaço em volta", (t, P) => {
  t.expect("buildTree(tokenize('<!-- a --><p>x'))", () => shownTree(P.buildTree(P.tokenize('<!-- a --><p>x'))), ['<!--  a  -->', '<html>', '  <head>', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<!DOCTYPE html>\\n<!-- b -->\\n<html>'))", () => shownTree(P.buildTree(P.tokenize('<!DOCTYPE html>\n<!-- b -->\n<html>'))), ['<!--  b  -->', '<html>', '  <head>', '  <body>']);
  t.expect("buildTree(tokenize('  \\n<p>x'))", () => shownTree(P.buildTree(P.tokenize('  \n<p>x'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<p>x</body><!-- c -->'))", () => shownTree(P.buildTree(P.tokenize('<p>x</body><!-- c -->'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"', '  <!--  c  -->']);
  t.expect("buildTree(tokenize('<p>x</html><!-- d -->'))", () => shownTree(P.buildTree(P.tokenize('<p>x</html><!-- d -->'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"', '<!--  d  -->']);
  t.expect("buildTree(tokenize('<p>x</html></html><!-- d -->'))", () => shownTree(P.buildTree(P.tokenize('<p>x</html></html><!-- d -->'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "x"', '<!--  d  -->']);
  t.expect("buildTree(tokenize('<html><!-- e --><head>'))", () => shownTree(P.buildTree(P.tokenize('<html><!-- e --><head>'))), ['<html>', '  <!--  e  -->', '  <head>', '  <body>']);
  t.expect("buildTree(tokenize('</div><!-- c -->x'))", () => shownTree(P.buildTree(P.tokenize('</div><!-- c -->x'))), ['<!--  c  -->', '<html>', '  <head>', '  <body>', '    "x"']);
  t.expect("buildTree(tokenize('<html></div><!-- f --><p>x'))", () => shownTree(P.buildTree(P.tokenize('<html></div><!-- f --><p>x'))), ['<html>', '  <!--  f  -->', '  <head>', '  <body>', '    <p>', '      "x"']);
});

test("Depois do body", (t, P) => {
  t.expect("buildTree(tokenize('<body>a</body>b'))", () => shownTree(P.buildTree(P.tokenize('<body>a</body>b'))), ['<html>', '  <head>', '  <body>', '    "ab"']);
  t.expect("buildTree(tokenize('<html><body></body></html>\\n  '))", () => shownTree(P.buildTree(P.tokenize('<html><body></body></html>\n  '))), ['<html>', '  <head>', '  <body>', '    "\\n  "']);
  t.expect("buildTree(tokenize('<body class=a><body id=b class=c>x'))", () => shownTree(P.buildTree(P.tokenize('<body class=a><body id=b class=c>x'))), ['<html>', '  <head>', '  <body>', '    class="a"', '    id="b"', '    "x"']);
  t.expect("buildTree(tokenize('<html lang=en><p>x<html dir=ltr>'))", () => shownTree(P.buildTree(P.tokenize('<html lang=en><p>x<html dir=ltr>'))), ['<html>', '  dir="ltr"', '  lang="en"', '  <head>', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<p>a</html>b'))", () => shownTree(P.buildTree(P.tokenize('<p>a</html>b'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "ab"']);
  t.expect("buildTree(tokenize('<p>x</body><html lang=en><!-- c -->'))", () => shownTree(P.buildTree(P.tokenize('<p>x</body><html lang=en><!-- c -->'))), ['<html>', '  lang="en"', '  <head>', '  <body>', '    <p>', '      "x"', '  <!--  c  -->']);
});

test("Texto bruto e uma página que acaba antes", (t, P) => {
  t.expect("buildTree(tokenize('<style>p > b {}</style><p>x'))", () => shownTree(P.buildTree(P.tokenize('<style>p > b {}</style><p>x'))), ['<html>', '  <head>', '    <style>', '      "p > b {}"', '  <body>', '    <p>', '      "x"']);
  t.expect("buildTree(tokenize('<title>a <b> c'))", () => shownTree(P.buildTree(P.tokenize('<title>a <b> c'))), ['<html>', '  <head>', '    <title>', '      "a <b> c"', '  <body>']);
  t.expect("buildTree(tokenize('<p>a<style>b'))", () => shownTree(P.buildTree(P.tokenize('<p>a<style>b'))), ['<html>', '  <head>', '  <body>', '    <p>', '      "a"', '      <style>', '        "b"']);
  t.expect("buildTree(tokenize('<div><ul><li>a'))", () => shownTree(P.buildTree(P.tokenize('<div><ul><li>a'))), ['<html>', '  <head>', '  <body>', '    <div>', '      <ul>', '        <li>', '          "a"']);
});

test("Os testes de árvore do html5lib", (t, P) => {
  checkTreeSuite(t, P, n => `as ${n} árvores do html5lib`);
});
