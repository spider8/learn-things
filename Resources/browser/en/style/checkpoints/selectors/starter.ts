// Compound and Selector are in the kernel. A selector list, or null when any part is outside
// the course: then the whole rule is dropped, as browsers do.
function parseSelectors(tokens: CssToken[]): Selector[] | null {
  return null;
}

// Whether the element is one the selector picks.
function matches(el: ElementNode, selector: Selector): boolean {
  return false;
}
