package main

// Accumulator returns a function that adds each value to the total and returns the total so far.
func Accumulator(initial int) func(int) int {
	total := initial
	return func(value int) int {
		total += value
		return total
	}
}
