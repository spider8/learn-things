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
