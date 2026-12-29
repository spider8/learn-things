package main

// Squares returns the square of each number, with a single allocation.
func Squares(numbers []int) []int {
	squares := make([]int, 0, len(numbers))
	for _, n := range numbers {
		squares = append(squares, n*n)
	}
	return squares
}
