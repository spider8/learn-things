package main

import "testing"

// Integers, with the smallest in the middle
func TestIntegers(t *testing.T) {
	low, high := Bounds([]int{7, 3, 9, 5})
	check(t, "the smallest", low, 3)
	check(t, "the largest", high, 9)
}

// All negative
func TestNegative(t *testing.T) {
	low, high := Bounds([]float64{-2.5, -0.5, -8})
	check(t, "the smallest", low, -8.0)
	check(t, "the largest", high, -0.5)
}

// A type made from float64
func TestDollars(t *testing.T) {
	low, high := Bounds([]Dollars{19.90, 4.50, 12})
	check(t, "the smallest", low, Dollars(4.50))
	check(t, "the largest", high, Dollars(19.90))
}

// Just one value, and none
func TestFew(t *testing.T) {
	low, high := Bounds([]int{4})
	check(t, "the smallest of one", low, 4)
	check(t, "the largest of one", high, 4)
	low, high = Bounds([]int{})
	check(t, "the smallest of none", low, 0)
	check(t, "the largest of none", high, 0)
}

// A type made from int
func TestAnotherType(t *testing.T) {
	type Floor int
	low, high := Bounds([]Floor{3, -1, 12})
	check(t, "the smallest", low, -1)
	check(t, "the largest", high, 12)
}
