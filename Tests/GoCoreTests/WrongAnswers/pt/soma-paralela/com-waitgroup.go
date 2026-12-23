package main

import "sync"

var somar = func(v []int) int {
	total := 0
	for _, n := range v {
		total += n
	}
	return total
}

func SomaParalela(v []int) int {
	meio := len(v) / 2
	var a, b int
	var wg sync.WaitGroup
	wg.Go(func() { a = somar(v[:meio]) })
	wg.Go(func() { b = somar(v[meio:]) })
	wg.Wait()
	return a + b
}
