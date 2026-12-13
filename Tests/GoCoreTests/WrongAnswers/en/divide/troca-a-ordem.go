package main

// Returns the remainder before the quotient.
func Divide(a, b int) (quotient, remainder int, ok bool) {
	if b == 0 {
		return 0, 0, false
	}
	return a % b, a / b, true
}
