package main

import "testing"

// An exact division has no remainder
func TestExact(t *testing.T) {
	q, r, ok := Divide(12, 4)
	check(t, "quotient of Divide(12, 4)", q, 3)
	check(t, "remainder of Divide(12, 4)", r, 0)
	check(t, "ok of Divide(12, 4)", ok, true)
}

// Seventeen by five leaves two
func TestWithRemainder(t *testing.T) {
	q, r, ok := Divide(17, 5)
	check(t, "quotient of Divide(17, 5)", q, 3)
	check(t, "remainder of Divide(17, 5)", r, 2)
	check(t, "ok of Divide(17, 5)", ok, true)
}

// The divisor is bigger than the dividend
func TestLargerDivisor(t *testing.T) {
	q, r, ok := Divide(3, 8)
	check(t, "quotient of Divide(3, 8)", q, 0)
	check(t, "remainder of Divide(3, 8)", r, 3)
	check(t, "ok of Divide(3, 8)", ok, true)
}

// You can't divide by zero
func TestByZero(t *testing.T) {
	q, r, ok := Divide(7, 0)
	check(t, "quotient of Divide(7, 0)", q, 0)
	check(t, "remainder of Divide(7, 0)", r, 0)
	check(t, "ok of Divide(7, 0)", ok, false)
}

// A negative divisor divides too
func TestNegativeDivisor(t *testing.T) {
	q, r, ok := Divide(12, -4)
	check(t, "quotient of Divide(12, -4)", q, -3)
	check(t, "remainder of Divide(12, -4)", r, 0)
	check(t, "ok of Divide(12, -4)", ok, true)
}
