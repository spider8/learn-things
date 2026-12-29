package main

func Quadrados(numeros []int) []int {
	quadrados := make([]int, len(numeros))
	for _, n := range numeros {
		quadrados = append(quadrados, n*n)
	}
	return quadrados
}
