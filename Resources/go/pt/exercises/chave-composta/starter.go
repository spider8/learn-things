// Faça compilar: uma slice não pode ser chave de mapa.

package main

// Tabuleiro guarda a jogada de cada casa, pela linha e pela coluna.
type Tabuleiro map[[]int]string

// Marcar grava a jogada na casa (linha, coluna).
func Marcar(t Tabuleiro, linha, coluna int, jogada string) {
	t[[]int{linha, coluna}] = jogada
}
