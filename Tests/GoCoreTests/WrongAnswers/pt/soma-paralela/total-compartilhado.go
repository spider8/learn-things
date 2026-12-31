package main

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

func ParallelSum(v []int) int {
	mid := len(v) / 2
	total := 0
	c := make(chan int)
	go func() { total += sum(v[:mid]); c <- 1 }()
	go func() { total += sum(v[mid:]); c <- 1 }()
	<-c
	<-c
	return total
}
