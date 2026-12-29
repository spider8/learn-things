package main

import "testing"

// Four digits
func TestFour(t *testing.T) {
	check(t, "DigitSum(1984)", DigitSum(1984), 22)
}

// A single digit, zero and the first with two digits
func TestOne(t *testing.T) {
	check(t, "DigitSum(7)", DigitSum(7), 7)
	check(t, "DigitSum(0)", DigitSum(0), 0)
	check(t, "DigitSum(9)", DigitSum(9), 9)
	check(t, "DigitSum(10)", DigitSum(10), 1)
}

// Zeros in the middle and at the end
func TestZeros(t *testing.T) {
	check(t, "DigitSum(5003)", DigitSum(5003), 8)
	check(t, "DigitSum(900)", DigitSum(900), 9)
}

// A long number
func TestLong(t *testing.T) {
	check(t, "DigitSum(999999999999)", DigitSum(999999999999), 108)
}
