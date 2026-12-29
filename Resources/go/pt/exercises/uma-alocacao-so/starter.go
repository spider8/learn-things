package main

// Quadrados devolve o quadrado de cada número, com uma alocação só.
func Quadrados(numeros []int) []int {
	var quadrados []int
	for _, n := range numeros {
		quadrados = append(quadrados, n*n)
	}
	return quadrados
}
