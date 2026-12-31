package main

// Board guarda a jogada de cada casa, pela linha e pela coluna.
type Board map[[2]int]string

// Mark grava a jogada na casa (linha, coluna).
func Mark(b Board, row, column int, move string) {
	b[[2]int{row, column}] = move
}
