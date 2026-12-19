// 0 for blanks, 1 for punctuation, 2 for word characters. With big (W, B, E) only 0 and 1.
function charClass(ch: string, big: boolean): number {
  return 0;
}

// The four walks of Vim. Each moves the walker count times and says whether it could.
function forwardWord(w: Walker, count: number, big: boolean, eol: boolean): boolean {
  return false;
}

function backWord(w: Walker, count: number, big: boolean, stop: boolean): boolean {
  return false;
}

function endWord(w: Walker, count: number, big: boolean, stop: boolean, empty: boolean): boolean {
  return false;
}

function backEndWord(w: Walker, count: number, big: boolean, eol: boolean): boolean {
  return false;
}

// w W b B e E ge gE, built on the four walks.
function wordMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  return null;
}
