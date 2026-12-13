package main

// Accumulator returns a function that adds each value to the total and returns the total so far.
func Accumulator(initial int) func(int) int {
	return func(value int) int {
		return value
	}
}
