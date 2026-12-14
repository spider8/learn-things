package main

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// Receives only one of the two partial sums.
func ParallelSum(v []int) int {
	mid := len(v) / 2
	partials := make(chan int, 2)
	go func() { partials <- sum(v[:mid]) }()
	go func() { partials <- sum(v[mid:]) }()
	return <-partials
}
