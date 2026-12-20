// CssToken, Declaration and Rule are in the kernel. The tokens follow CSS Syntax, cut down to what
// the course reads: no escapes, no url(), no unicode ranges.
function tokenizeCSS(css: string): CssToken[] {
  return [];
}

// The rules of a style sheet, each with the tokens of its prelude (the selector, untouched) and
// its declarations. At-rules are skipped; a broken declaration is dropped, the rest stays.
function parseStylesheet(css: string): Rule[] {
  return [];
}
