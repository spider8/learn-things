package main

// n%2 == 1 for odd fails with negatives, but the mistake here is a different one: it skips zero.
func Evens(v []int) []int {
	var evens []int
	for _, n := range v {
		if n != 0 && n%2 == 0 {
			evens = append(evens, n)
		}
	}
	return evens
}
