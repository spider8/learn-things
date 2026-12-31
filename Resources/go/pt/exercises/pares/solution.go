package main

// Evens devolve os números pares de v, numa slice nova.
func Evens(v []int) []int {
	var evens []int
	for _, n := range v {
		if n%2 == 0 {
			evens = append(evens, n)
		}
	}
	return evens
}
