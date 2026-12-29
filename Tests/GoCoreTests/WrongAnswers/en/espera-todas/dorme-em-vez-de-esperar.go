package main

import (
	"sync"
	"time"
)

var square = func(n int) int { return n * n }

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
	time.Sleep(time.Millisecond)
	wg.Wait()

	total := 0
	for _, s := range squares {
		total += s
	}
	return total
}
