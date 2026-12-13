package main

// Tabuleiro guarda a jogada de cada casa, pela linha e pela coluna.
type Tabuleiro map[[2]int]string

// Marcar grava a jogada na casa (linha, coluna).
func Marcar(t Tabuleiro, linha, coluna int, jogada string) {
	t[[2]int{linha, coluna}] = jogada
}
