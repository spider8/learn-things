package main

// Accumulator devolve uma função que soma cada valor ao total e devolve o total até ali.
func Accumulator(initial int) func(int) int {
	total := initial
	return func(value int) int {
		total += value
		return total
	}
}
