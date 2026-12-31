package main

import "sync"

var sum = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

func ParallelSum(v []int) int {
	mid := len(v) / 2
	var a, b int
	var wg sync.WaitGroup
	wg.Go(func() { a = sum(v[:mid]) })
	wg.Go(func() { b = sum(v[mid:]) })
	wg.Wait()
	return a + b
}
