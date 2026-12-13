package main

// Guarda o total numa variável do pacote: todos os acumuladores dividem o mesmo.
var total int

func Acumulador(inicial int) func(int) int {
	total = inicial
	return func(valor int) int {
		total += valor
		return total
	}
}
