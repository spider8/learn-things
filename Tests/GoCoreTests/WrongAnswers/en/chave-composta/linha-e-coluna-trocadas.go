package main

// Board stores the move on each square, by row and column.
type Board map[[2]int]string

// Mark records the move on the square (row, column).
func Mark(b Board, row, column int, move string) {
	b[[2]int{column, row}] = move
}
