package main

// With no odd number, returns the slice it received, and not a new one.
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
