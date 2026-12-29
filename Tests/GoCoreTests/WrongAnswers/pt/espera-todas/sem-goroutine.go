package main

var quadrado = func(n int) int { return n * n }

func SomaDosQuadrados(v []int) int {
	total := 0
	for _, n := range v {
		total += quadrado(n)
	}
	return total
}
