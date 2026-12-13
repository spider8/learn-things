package main

// Pares devolve os números pares de v, numa slice nova.
func Pares(v []int) []int {
	var pares []int
	for _, n := range v {
		if n%2 == 0 {
			pares = append(pares, n)
		}
	}
	return pares
}
