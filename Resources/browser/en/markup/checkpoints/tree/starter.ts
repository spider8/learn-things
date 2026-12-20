// Elements that close an open <p> when they start.
const CLOSES_P = new Set([
  'address', 'article', 'aside', 'blockquote', 'div', 'dl', 'footer', 'header', 'main', 'nav', 'ol', 'p',
  'section', 'ul', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'hr', 'pre',
]);
const HEADINGS = new Set(['h1', 'h2', 'h3', 'h4', 'h5', 'h6']);
const VOID = new Set(['area', 'base', 'br', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'wbr']);
const IN_HEAD = new Set(['base', 'link', 'meta', 'style', 'title', 'script']);
// Elements a closing tag cannot pass: "special" in the specification.
const SPECIAL = new Set([...CLOSES_P, 'body', 'head', 'html', 'li', 'br', 'img', 'meta', 'link', 'base', 'style', 'title', 'script']);
// End tags that are implied when another element closes: </p> and </li> can be left out.
const IMPLIED_END = new Set(['dd', 'dt', 'li', 'p']);

// The kernel gives you createDocument(), createElement(tag, attrs), createText(data),
// createComment(data) and appendChild(parent, child).
function buildTree(tokens: Token[]): DocumentNode {
  return createDocument();
}
