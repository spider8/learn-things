package main

// Builds a new slice and assigns it to the local variable: the caller doesn't see it.
func Reverse(v []int) {
	reversed := make([]int, 0, len(v))
	for i := len(v) - 1; i >= 0; i-- {
		reversed = append(reversed, v[i])
	}
	v = reversed
	_ = v
}
