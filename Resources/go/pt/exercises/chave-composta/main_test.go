package main

import "testing"

// Marca uma casa
func TestMark(t *testing.T) {
	board := Board{}
	Mark(board, 1, 2, "X")
	check(t, "a casa (1, 2)", board[[2]int{1, 2}], "X")
	check(t, "casas marcadas", len(board), 1)
}

// Marcar de novo troca a jogada
func TestReplace(t *testing.T) {
	board := Board{}
	Mark(board, 0, 0, "X")
	Mark(board, 0, 0, "O")
	check(t, "a casa (0, 0)", board[[2]int{0, 0}], "O")
	check(t, "casas marcadas", len(board), 1)
}
