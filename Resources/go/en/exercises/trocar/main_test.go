package main

import "testing"

// Swaps two numbers
func TestSwap(t *testing.T) {
	x, y := 3, 8
	Swap(&x, &y)
	check(t, "x after the swap", x, 8)
	check(t, "y after the swap", y, 3)
}

// The same variable on both sides stays the same
func TestSame(t *testing.T) {
	x := 5
	Swap(&x, &x)
	check(t, "x swapped with itself", x, 5)
}
