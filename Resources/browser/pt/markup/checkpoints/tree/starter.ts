// Elementos que fecham um <p> aberto quando começam.
const CLOSES_P = new Set([
  'address', 'article', 'aside', 'blockquote', 'div', 'dl', 'footer', 'header', 'main', 'nav', 'ol', 'p',
  'section', 'ul', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'hr', 'pre',
]);
const HEADINGS = new Set(['h1', 'h2', 'h3', 'h4', 'h5', 'h6']);
const VOID = new Set(['area', 'base', 'br', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'wbr']);
const IN_HEAD = new Set(['base', 'link', 'meta', 'style', 'title', 'script']);
// Elementos que uma tag de fim não atravessa: "special" na especificação.
const SPECIAL = new Set([...CLOSES_P, 'body', 'head', 'html', 'li', 'br', 'img', 'meta', 'link', 'base', 'style', 'title', 'script']);
// Tags de fim implícitas quando outro elemento fecha: </p> e </li> podem faltar.
const IMPLIED_END = new Set(['dd', 'dt', 'li', 'p']);

// O núcleo dá createDocument(), createElement(tag, attrs), createText(data),
// createComment(data) e appendChild(parent, child).
function buildTree(tokens: Token[]): DocumentNode {
  return createDocument();
}
