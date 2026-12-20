// Pronto: o estilo de um bloco anônimo, que herda o que o pai passa adiante.
function anonymousStyle(parent: Style): Style {
  const style: Style = { ...INITIAL_STYLE, display: 'block' };
  for (const name of INHERITED) (style as any)[name] = (parent as any)[name];
  return style;
}

// A árvore de caixas do elemento, com o estilo de cada elemento vindo de styleOf. Box e newBox
// estão no núcleo.
function buildBoxes(el: ElementNode, styleOf: (el: ElementNode) => Style): Box {
  return newBox('block', el, styleOf(el));
}
