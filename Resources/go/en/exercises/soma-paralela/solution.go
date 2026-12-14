package main

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

// ParallelSum adds up v in two goroutines, one for each half.
func ParallelSum(v []int) int {
	mid := len(v) / 2
	partials := make(chan int)
	go func() { partials <- sum(v[:mid]) }()
	go func() { partials <- sum(v[mid:]) }()
	return <-partials + <-partials
}
