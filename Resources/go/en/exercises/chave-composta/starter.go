// Make it compile: a slice can't be a map key.

package main

// Board stores the move on each square, by row and column.
type Board map[[]int]string

// Mark records the move on the square (row, column).
func Mark(b Board, row, column int, move string) {
	b[[]int{row, column}] = move
}
