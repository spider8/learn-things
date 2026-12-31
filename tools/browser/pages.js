// Random pages within the course's subset, for conform.swift to compare the reference engine with
// WebKit. The same seed gives the same page.

var Pages = (() => {
  let seed = 1;
  const rnd = n => {
    seed = (seed * 1103515245 + 12345) % 2147483648;
    return seed % n;
  };
  const pick = list => list[rnd(list.length)];
  const WORDS = ('a an the of browser engine layout tree style cascade WAVE Tofu quickly jumped, over lazy dogs. ' +
    'internationalization is hard; widths & kerning matter! AV To Ty yo-yo x-5 1234 x mmm iii llll fifty-five ' +
    'café ação naïve office flow fi &amp; &copy; &lt;tag&gt; &mdash; R$&nbsp;10 “aspas” it’s').split(' ');
  const FAMILIES = ['Helvetica', 'Georgia', 'Times', 'Verdana', 'Menlo', 'Georgia, serif', 'NoSuchFont, sans-serif', 'serif'];
  const COLORS = ['red', 'navy', '#333', '#0a7', 'teal', 'orange', 'rgb-not-supported', 'transparent'];
  let ids = 0;

  const lineHeight = () => pick(['normal', '1.4', '1', '20px', '1.5em', '120%', '18px']);

  function words(n) {
    const out = [];
    for (let i = 0; i < n; i++) {
      const w = pick(WORDS);
      const r = rnd(14);
      if (r === 0) out.push(`<b>${w}</b>`);
      else if (r === 1) out.push(`<i>${w}</i>`);
      else if (r === 2) out.push(`<b><i>${w}</i></b>`);
      else if (r === 3) out.push(`<span id=e${ids++} style="font-size: ${10 + rnd(20)}px">${w} ${pick(WORDS)}</span>`);
      else if (r === 4) out.push(`<span id=e${ids++} style="color: ${pick(COLORS)}; background-color: ${pick(COLORS)}">${w}</span>`);
      else if (r === 5 && rnd(3) === 0) out.push(`${w}<br>`);
      else if (r === 6) out.push(`<a id=e${ids++} href="p${rnd(9)}.html">${w} ${pick(WORDS)}</a>`);
      else out.push(w);
    }
    return out.join(rnd(8) === 0 ? '  \n ' : ' ');
  }

  function blockStyle() {
    const st = [];
    if (rnd(3) === 0) st.push(`width: ${rnd(4) === 0 ? 30 + rnd(70) + '%' : 120 + rnd(500) + 'px'}`);
    if (rnd(3) === 0) st.push(`padding: ${rnd(20)}px ${rnd(3) ? rnd(15) + 'px' : ''}`);
    if (rnd(3) === 0) st.push(`border: ${rnd(6)}px ${pick(['solid', 'solid', ''])} ${pick(COLORS)}`);
    if (rnd(5) === 0) st.push(`border-left: ${rnd(9)}px solid ${pick(COLORS)}`);
    if (rnd(3) === 0) st.push(`margin: ${rnd(40) - 5}px ${pick(['auto', rnd(30) + 'px', '0'])}`);
    if (rnd(4) === 0) st.push(`font-size: ${10 + rnd(16)}px`);
    if (rnd(4) === 0) st.push(`line-height: ${lineHeight()}`);
    if (rnd(4) === 0) st.push(`text-align: ${pick(['left', 'center', 'right'])}`);
    if (rnd(5) === 0) st.push(`background-color: ${pick(COLORS)}`);
    if (rnd(6) === 0) st.push(`font-family: ${pick(FAMILIES)}`);
    if (rnd(8) === 0) st.push(`height: ${rnd(80)}px`);
    return st.join('; ');
  }

  function block(depth) {
    const id = 'e' + ids++;
    const r = rnd(depth > 1 ? 5 : 9);
    if (r < 2) return `<p id=${id} style="${blockStyle()}">${words(3 + rnd(50))}${rnd(4) ? '</p>' : ''}`;
    if (r === 2) {
      const h = 1 + rnd(6);
      return `<h${h} id=${id}>${words(1 + rnd(8))}</h${h}>`;
    }
    if (r === 3) return `<p id=${id}></p>`;
    if (r === 4) return `<blockquote id=${id}>${words(2 + rnd(20))}</blockquote>`;
    // A div with blocks and, sometimes, loose text between them: anonymous boxes.
    const kids = [];
    for (let k = 0, n = 1 + rnd(3); k < n; k++) {
      if (rnd(4) === 0) kids.push(words(1 + rnd(10)));
      kids.push(block(depth + 1));
    }
    if (rnd(4) === 0) kids.push(words(1 + rnd(6)));
    return `<div id=${id} style="${blockStyle()}">\n${kids.join('\n')}\n</div>`;
  }

  function make(n) {
    seed = n * 7919 + 1;
    ids = 0;
    const fam = pick(FAMILIES);
    const size = 11 + rnd(14);
    const blocks = Array.from({ length: 2 + rnd(5) }, () => block(0)).join('\n');
    const css = `body { font: ${size}px ${fam}; line-height: ${lineHeight()} }` +
      (rnd(2) ? `\n.note { color: ${pick(COLORS)} } div > p { margin-top: ${rnd(20)}px } blockquote p, #e1 { font-style: italic }` : '') +
      (rnd(3) === 0 ? '\n@media print { body { margin: 0 } } p:hover { color: red } h1 { margin: 0 !important }' : '');
    const head = rnd(4) === 0 ? '' : `<head><title>Page ${n}</title><style>${css}</style></head>`;
    const style = head ? '' : `<style>${css}</style>`;
    // Without the doctype WebKit goes into quirks mode, outside the course: the doctype always
    // stays, and sometimes the tags the tree creates on its own are missing.
    return rnd(5) === 0
      ? `<!doctype html>${style}\n${blocks}`
      : `<!doctype html><html>${head}<body>${style}\n${blocks}\n</body></html>`;
  }

  return { make };
})();
