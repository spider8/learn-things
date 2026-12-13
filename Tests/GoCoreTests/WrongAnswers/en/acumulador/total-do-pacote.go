package main

// Keeps the total in a package variable: all the accumulators share the same one.
var total int

func Accumulator(initial int) func(int) int {
	total = initial
	return func(value int) int {
		total += value
		return total
	}
}
