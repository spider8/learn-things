// The display list of a page: what to draw, in order. A DisplayItem (kernel) is a rect, with
// x, y, width, height and color, or a text, with its baseline point, font and color. A color is
// [r, g, b, alpha]: one with alpha 0 draws nothing.
function paint(root: Box): DisplayItem[] {
  return [];
}
