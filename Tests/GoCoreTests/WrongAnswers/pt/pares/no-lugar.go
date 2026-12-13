package main

// Reaproveita o array de v: estraga a slice recebida.
func Pares(v []int) []int {
	pares := v[:0]
	for _, n := range v {
		if n%2 == 0 {
			pares = append(pares, n)
		}
	}
	return pares
}
