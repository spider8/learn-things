package main

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// Soma as duas metades, mas uma depois da outra, sem goroutines.
func ParallelSum(v []int) int {
	mid := len(v) / 2
	return sum(v[:mid]) + sum(v[mid:])
}
