package main

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// ParallelSum soma v em duas goroutines, uma para cada metade.
func ParallelSum(v []int) int {
	return 0
}
