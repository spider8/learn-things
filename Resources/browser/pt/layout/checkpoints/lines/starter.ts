// Um trecho é um pedaço de texto numa fonte só, de uma caixa de texto, ou uma quebra forçada.
// Line e LineItem estão no núcleo; measureText(texto, fonte) dá uma largura em pixels.
type Run = { text: string; box: Box; font: Font } | { break: true; box: Box };

// Os trechos de um bloco de texto partidos em linhas de no máximo width. Cada item é uma palavra
// com o espaço que vem depois dela, no seu x a partir do começo da linha.
function breakLines(runs: Run[], width: number): Line[] {
  return [];
}
