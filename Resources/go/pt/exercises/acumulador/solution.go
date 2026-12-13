package main

// Acumulador devolve uma função que soma cada valor ao total e devolve o total até ali.
func Acumulador(inicial int) func(int) int {
	total := inicial
	return func(valor int) int {
		total += valor
		return total
	}
}
