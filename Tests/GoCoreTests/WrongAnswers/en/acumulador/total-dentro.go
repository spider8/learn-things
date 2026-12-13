package main

// Creates the total inside the returned function: it starts over on every call.
func Accumulator(initial int) func(int) int {
	return func(value int) int {
		total := initial
		total += value
		return total
	}
}
