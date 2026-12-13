// Faça compilar: MinMax devolve dois valores, e cada chamada recebe um só.

package main

// MinMax devolve o menor e o maior de dois números.
func MinMax(a, b int) (int, int) {
	if a < b {
		return a, b
	}
	return b, a
}

// Amplitude devolve a distância entre o menor e o maior dos dois números.
func Amplitude(a, b int) int {
	menor := MinMax(a, b)
	maior := MinMax(a, b)
	return maior - menor
}
