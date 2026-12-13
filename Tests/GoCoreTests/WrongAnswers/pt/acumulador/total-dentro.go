package main

// Cria o total dentro da função devolvida: ele recomeça a cada chamada.
func Acumulador(inicial int) func(int) int {
	return func(valor int) int {
		total := inicial
		total += valor
		return total
	}
}
