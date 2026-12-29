package main

func Quadrados(numeros []int) []int {
	for i, n := range numeros {
		numeros[i] = n * n
	}
	return numeros
}
