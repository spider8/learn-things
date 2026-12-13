package main

// Acumulador devolve uma função que soma cada valor ao total e devolve o total até ali.
func Acumulador(inicial int) func(int) int {
	return func(valor int) int {
		return valor
	}
}
