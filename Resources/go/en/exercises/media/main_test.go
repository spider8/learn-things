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

// Another average with decimals
func TestAnotherFraction(t *testing.T) {
	check(t, "AverageOfThree(2, 3, 3)", AverageOfThree(2, 3, 3), 8.0/3)
}
