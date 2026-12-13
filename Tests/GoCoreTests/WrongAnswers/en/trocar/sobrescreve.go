package main

// Without the double assignment, the first value is lost.
func Swap(a, b *int) {
	*a = *b
	*b = *a
}
