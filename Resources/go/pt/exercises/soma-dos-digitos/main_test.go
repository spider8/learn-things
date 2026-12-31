package main

import "testing"

// Quatro dígitos
func TestFour(t *testing.T) {
	check(t, "DigitSum(1984)", DigitSum(1984), 22)
}

// Um dígito só, o zero e o primeiro de dois dígitos
func TestOne(t *testing.T) {
	check(t, "DigitSum(7)", DigitSum(7), 7)
	check(t, "DigitSum(0)", DigitSum(0), 0)
	check(t, "DigitSum(9)", DigitSum(9), 9)
	check(t, "DigitSum(10)", DigitSum(10), 1)
}

// Zeros no meio e no fim
func TestZeros(t *testing.T) {
	check(t, "DigitSum(5003)", DigitSum(5003), 8)
	check(t, "DigitSum(900)", DigitSum(900), 9)
}

// Um número comprido
func TestLong(t *testing.T) {
	check(t, "DigitSum(999999999999)", DigitSum(999999999999), 108)
}
