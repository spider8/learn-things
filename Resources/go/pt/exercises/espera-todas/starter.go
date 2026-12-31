package main

import "sync"

var square = func(n int) int { return n * n }

// SumOfSquares calcula cada quadrado numa goroutine e devolve a soma.
func SumOfSquares(v []int) int {
	squares := make([]int, len(v))
	var wg sync.WaitGroup
	for i, n := range v {
		go func() {
			wg.Add(1)
			defer wg.Done()
			squares[i] = square(n)
		}()
	}
	wg.Wait()

	total := 0
	for _, s := range squares {
		total += s
	}
	return total
}
