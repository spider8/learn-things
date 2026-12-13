package main

// Reuses the array of v: ruins the slice it received.
func Evens(v []int) []int {
	evens := v[:0]
	for _, n := range v {
		if n%2 == 0 {
			evens = append(evens, n)
		}
	}
	return evens
}
