package main

// Swaps the addresses, which are local copies: nothing changes outside.
func Swap(a, b *int) {
	a, b = b, a
	_, _ = a, b
}
