// A run is a stretch of text in one font, from one text box, or a forced break. Line and
// LineItem are in the kernel; measureText(text, font) gives a width in pixels.
type Run = { text: string; box: Box; font: Font } | { break: true; box: Box };

// The runs of a block of text broken into lines no wider than width. Each item is a word with
// the space that follows it, at its x from the start of the line.
function breakLines(runs: Run[], width: number): Line[] {
  return [];
}
