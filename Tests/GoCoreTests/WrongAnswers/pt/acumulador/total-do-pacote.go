package main

// Guarda o total numa variável do pacote: todos os acumuladores dividem o mesmo.
var total int

func Accumulator(initial int) func(int) int {
	total = initial
	return func(value int) int {
		total += value
		return total
	}
}
