package main

// Evens returns the even numbers of v, in a new slice.
func Evens(v []int) []int {
	var evens []int
	for _, n := range v {
		if n%2 == 0 {
			evens = append(evens, n)
		}
	}
	return evens
}
