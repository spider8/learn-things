package main

import "testing"

// Numbers
func TestNumbers(t *testing.T) {
	check(t, "Max([3 9 4])", Max([]int{3, 9, 4}), 9)
	check(t, "Max([-1.5 -0.5])", Max([]float64{-1.5, -0.5}), -0.5)
	check(t, "Max([9 3 4])", Max([]int{9, 3, 4}), 9)
	check(t, "Max([5])", Max([]int{5}), 5)
}

// Strings, in dictionary order
func TestStrings(t *testing.T) {
	check(t, "Max([banana apple cherry])", Max([]string{"banana", "apple", "cherry"}), "cherry")
}

// Other numbers, and a type made from string
func TestOtherTypes(t *testing.T) {
	type City string
	check(t, "Max of three uint8", Max([]uint8{7, 200, 31}), 200)
	check(t, "Max of two City", Max([]City{"Olinda", "Recife"}), "Recife")
}
