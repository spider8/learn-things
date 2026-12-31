package main

// MinMax devolve o menor e o maior de dois números.
func MinMax(a, b int) (int, int) {
	if a < b {
		return a, b
	}
	return b, a
}

// Spread devolve a distância entre o menor e o maior dos dois números.
func Spread(a, b int) int {
	low, high := MinMax(a, b)
	return high - low
}
