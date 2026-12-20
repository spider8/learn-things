// Compound e Selector estão no núcleo. Uma lista de seletores, ou null quando alguma parte está
// fora do curso: aí a regra inteira cai, como fazem os navegadores.
function parseSelectors(tokens: CssToken[]): Selector[] | null {
  return null;
}

// Se o elemento é um dos que o seletor pega.
function matches(el: ElementNode, selector: Selector): boolean {
  return false;
}
