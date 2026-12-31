package main

import "testing"

// Uma média exata
func TestExact(t *testing.T) {
	check(t, "AverageOfThree(6, 7, 8)", AverageOfThree(6, 7, 8), 7.0)
}

// As casas decimais não se perdem
func TestWithDecimals(t *testing.T) {
	check(t, "AverageOfThree(7, 8, 10)", AverageOfThree(7, 8, 10), 25.0/3)
}

// Outra média quebrada
func TestAnotherFraction(t *testing.T) {
	check(t, "AverageOfThree(2, 3, 3)", AverageOfThree(2, 3, 3), 8.0/3)
}
