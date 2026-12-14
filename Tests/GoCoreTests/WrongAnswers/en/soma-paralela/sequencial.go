package main

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// Adds up both halves, but one after the other, with no goroutines.
func ParallelSum(v []int) int {
	mid := len(v) / 2
	return sum(v[:mid]) + sum(v[mid:])
}
