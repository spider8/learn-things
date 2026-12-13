package main

// Swaps all the way to the end: each pair is swapped twice and everything goes back in place.
func Reverse(v []int) {
	for i := 0; i < len(v); i++ {
		j := len(v) - 1 - i
		v[i], v[j] = v[j], v[i]
	}
}
