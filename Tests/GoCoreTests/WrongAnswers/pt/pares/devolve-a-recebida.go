package main

// Sem nenhum ímpar, devolve a própria slice recebida, e não uma nova.
func Evens(v []int) []int {
	var evens []int
	for _, n := range v {
		if n%2 == 0 {
			evens = append(evens, n)
		}
	}
	if len(evens) == len(v) {
		return v
	}
	return evens
}
