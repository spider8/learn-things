// CssToken, Declaration e Rule estão no núcleo. Os tokens seguem o CSS Syntax, reduzido ao que o
// curso lê: sem escapes, sem url(), sem intervalos de unicode.
function tokenizeCSS(css: string): CssToken[] {
  return [];
}

// As regras de uma folha de estilo, cada uma com os tokens do começo (o seletor, intocado) e as
// declarações. Regras com @ são puladas; uma declaração quebrada cai, e o resto fica.
function parseStylesheet(css: string): Rule[] {
  return [];
}
