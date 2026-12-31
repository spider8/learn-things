package main

// Squares devolve o quadrado de cada número, com uma alocação só.
func Squares(numbers []int) []int {
	squares := make([]int, 0, len(numbers))
	for _, n := range numbers {
		squares = append(squares, n*n)
	}
	return squares
}
