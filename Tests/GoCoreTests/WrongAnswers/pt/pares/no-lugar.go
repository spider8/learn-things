package main

// Reaproveita o array de v: estraga a slice recebida.
func Evens(v []int) []int {
	evens := v[:0]
	for _, n := range v {
		if n%2 == 0 {
			evens = append(evens, n)
		}
	}
	return evens
}
