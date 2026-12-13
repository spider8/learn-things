package main

// Divide returns the quotient and the remainder of a by b. When b is zero, ok is false.
func Divide(a, b int) (quotient, remainder int, ok bool) {
	if b == 0 {
		return 0, 0, false
	}
	return a / b, a % b, true
}
