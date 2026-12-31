package main

// Largest devolve o maior número de v e true, ou 0 e false se v estiver vazia.
func Largest(v []int) (int, bool) {
	if len(v) == 0 {
		return 0, false
	}
	largest := v[0]
	for _, n := range v[1:] {
		if n > largest {
			largest = n
		}
	}
	return largest, true
}
