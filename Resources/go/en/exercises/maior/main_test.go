package main

import "testing"

// An ordinary list
func TestOrdinary(t *testing.T) {
	n, ok := Largest([]int{4, 9, 2, 7})
	check(t, "Largest([4 9 2 7])", n, 9)
	check(t, "the ok of Largest([4 9 2 7])", ok, true)
}

// The largest can be the first or the last
func TestEnds(t *testing.T) {
	n, _ := Largest([]int{12, 3, 5})
	check(t, "Largest([12 3 5])", n, 12)
	n, _ = Largest([]int{1, 3, 50})
	check(t, "Largest([1 3 50])", n, 50)
}

// All negative
func TestNegative(t *testing.T) {
	n, ok := Largest([]int{-8, -2, -5})
	check(t, "Largest([-8 -2 -5])", n, -2)
	check(t, "the ok of Largest([-8 -2 -5])", ok, true)
}

// An empty slice has no largest
func TestEmpty(t *testing.T) {
	n, ok := Largest(nil)
	check(t, "Largest(nil)", n, 0)
	check(t, "the ok of Largest(nil)", ok, false)
	n, ok = Largest([]int{})
	check(t, "Largest([])", n, 0)
	check(t, "the ok of Largest([])", ok, false)
}
