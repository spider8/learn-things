package main

func Squares(numbers []int) []int {
	squares := make([]int, len(numbers))
	for _, n := range numbers {
		squares = append(squares, n*n)
	}
	return squares
}
