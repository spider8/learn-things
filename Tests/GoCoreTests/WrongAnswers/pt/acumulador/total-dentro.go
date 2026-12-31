package main

// Cria o total dentro da função devolvida: ele recomeça a cada chamada.
func Accumulator(initial int) func(int) int {
	return func(value int) int {
		total := initial
		total += value
		return total
	}
}
