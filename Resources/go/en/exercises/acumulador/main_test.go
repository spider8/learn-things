package main

import "testing"

// The first call adds to the initial value
func TestFirst(t *testing.T) {
	balance := Accumulator(10)
	check(t, "balance(5)", balance(5), 15)
}

// The total carries over from one call to the next
func TestCarriesOver(t *testing.T) {
	balance := Accumulator(10)
	balance(5)
	check(t, "balance(-3) after balance(5)", balance(-3), 12)
	check(t, "balance(0) right after", balance(0), 12)
}

// Two accumulators don't mix
func TestIndependent(t *testing.T) {
	a := Accumulator(0)
	b := Accumulator(100)
	a(1)
	b(1)
	check(t, "a(1) the second time", a(1), 2)
	check(t, "b(1) the second time", b(1), 102)
}
