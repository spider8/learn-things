package main

import (
	"sync"
	"time"
)

var quadrado = func(n int) int { return n * n }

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
	time.Sleep(time.Millisecond)
	wg.Wait()

	total := 0
	for _, q := range quadrados {
		total += q
	}
	return total
}
