package main

// Sem nenhum ímpar, devolve a própria slice recebida, e não uma nova.
func Pares(v []int) []int {
	var pares []int
	for _, n := range v {
		if n%2 == 0 {
			pares = append(pares, n)
		}
	}
	if len(pares) == len(v) {
		return v
	}
	return pares
}
