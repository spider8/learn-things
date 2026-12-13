package main

import "testing"

// Marks a square
func TestMark(t *testing.T) {
	board := Board{}
	Mark(board, 1, 2, "X")
	check(t, "square (1, 2)", board[[2]int{1, 2}], "X")
	check(t, "marked squares", len(board), 1)
}

// Marking again replaces the move
func TestReplace(t *testing.T) {
	board := Board{}
	Mark(board, 0, 0, "X")
	Mark(board, 0, 0, "O")
	check(t, "square (0, 0)", board[[2]int{0, 0}], "O")
	check(t, "marked squares", len(board), 1)
}
