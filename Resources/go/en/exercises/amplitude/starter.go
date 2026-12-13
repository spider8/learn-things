// Make it compile: MinMax returns two values, and each call receives only one.

package main

// MinMax returns the smaller and the larger of two numbers.
func MinMax(a, b int) (int, int) {
	if a < b {
		return a, b
	}
	return b, a
}

// Spread returns the distance between the smaller and the larger of the two numbers.
func Spread(a, b int) int {
	low := MinMax(a, b)
	high := MinMax(a, b)
	return high - low
}
