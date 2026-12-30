package main

import "testing"

// An ordinary division has no error
func TestOrdinary(t *testing.T) {
	n, err := Divide(17, 5)
	check(t, "the result of Divide(17, 5)", n, 3)
	check(t, "the error of Divide(17, 5) is nil", err == nil, true)
}

// Dividing by zero returns an error instead of panicking
func TestByZero(t *testing.T) {
	n, err := Divide(8, 0)
	check(t, "the error of Divide(8, 0) exists", err != nil, true)
	check(t, "the result of Divide(8, 0)", n, 0)
	if err != nil {
		check(t, "the error message", err.Error(), "division by zero")
	}
}

// Zero divided by something is still zero, with no error
func TestZeroOnTop(t *testing.T) {
	n, err := Divide(0, 4)
	check(t, "the result of Divide(0, 4)", n, 0)
	check(t, "the error of Divide(0, 4) is nil", err == nil, true)
}

// A negative divisor is not zero
func TestNegativeDivisor(t *testing.T) {
	n, err := Divide(12, -4)
	check(t, "the result of Divide(12, -4)", n, -3)
	check(t, "the error of Divide(12, -4) is nil", err == nil, true)
}
