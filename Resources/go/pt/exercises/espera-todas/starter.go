package main

import "sync"

var quadrado = func(n int) int { return n * n }

// SomaDosQuadrados calcula cada quadrado numa goroutine e devolve a soma.
func SomaDosQuadrados(v []int) int {
	quadrados := make([]int, len(v))
	var wg sync.WaitGroup
	for i, n := range v {
		go func() {
			wg.Add(1)
			defer wg.Done()
			quadrados[i] = quadrado(n)
		}()
	}
	wg.Wait()

	total := 0
	for _, q := range quadrados {
		total += q
	}
	return total
}
