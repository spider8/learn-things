package main

var square = func(n int) int { return n * n }

func SumOfSquares(v []int) int {
	total := 0
	for _, n := range v {
		total += square(n)
	}
	return total
}
