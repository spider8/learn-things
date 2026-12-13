package main

import "testing"

// In ascending order
func TestAscending(t *testing.T) {
	check(t, "Spread(3, 10)", Spread(3, 10), 7)
}

// The order of the arguments doesn't matter
func TestDescending(t *testing.T) {
	check(t, "Spread(10, 3)", Spread(10, 3), 7)
}

// Negative numbers
func TestNegatives(t *testing.T) {
	check(t, "Spread(-5, 5)", Spread(-5, 5), 10)
}

// Two equal numbers
func TestEqual(t *testing.T) {
	check(t, "Spread(4, 4)", Spread(4, 4), 0)
}
