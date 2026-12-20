// Given: the style of an anonymous block, which inherits what its parent passes down.
function anonymousStyle(parent: Style): Style {
  const style: Style = { ...INITIAL_STYLE, display: 'block' };
  for (const name of INHERITED) (style as any)[name] = (parent as any)[name];
  return style;
}

// The box tree of the element, with the style of each element from styleOf. Box and newBox are in
// the kernel.
function buildBoxes(el: ElementNode, styleOf: (el: ElementNode) => Style): Box {
  return newBox('block', el, styleOf(el));
}
