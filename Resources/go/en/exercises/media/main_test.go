package main

import "testing"

// An exact average
func TestExact(t *testing.T) {
	check(t, "AverageOfThree(6, 7, 8)", AverageOfThree(6, 7, 8), 7.0)
}

// The decimal places are not lost
func TestWithDecimals(t *testing.T) {
	check(t, "AverageOfThree(7, 8, 10)", AverageOfThree(7, 8, 10), 25.0/3)
}

// A fraction of a point counts too
func TestFraction(t *testing.T) {
	check(t, "AverageOfThree(1, 2, 2)", AverageOfThree(1, 2, 2), 5.0/3)
}
