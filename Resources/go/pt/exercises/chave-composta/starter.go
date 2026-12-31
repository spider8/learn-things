// Faça compilar: uma slice não pode ser chave de mapa.

package main

// Board guarda a jogada de cada casa, pela linha e pela coluna.
type Board map[[]int]string

// Mark grava a jogada na casa (linha, coluna).
func Mark(b Board, row, column int, move string) {
	b[[]int{row, column}] = move
}
