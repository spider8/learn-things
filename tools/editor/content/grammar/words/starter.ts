// en: 0 for blanks, 1 for punctuation, 2 for word characters. With big (W, B, E) only 0 and 1.
// pt: 0 para brancos, 1 para pontuação, 2 para caracteres de palavra. Com big (W, B, E), só 0 e 1.
function charClass(ch: string, big: boolean): number {
  return 0;
}

// en: The four walks of Vim. Each moves the walker count times and says whether it could.
// pt: As quatro caminhadas do Vim. Cada uma anda o walker count vezes e diz se conseguiu.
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

// en: w W b B e E ge gE, built on the four walks.
// pt: w W b B e E ge gE, feitos com as quatro caminhadas.
function wordMotion(doc: Doc, pos: Pos, m: MotionContext): Motion | null {
  return null;
}
