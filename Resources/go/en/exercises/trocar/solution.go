package main

// Swap swaps the values of the variables pointed to by a and b.
func Swap(a, b *int) {
	*a, *b = *b, *a
}
