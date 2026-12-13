package main

// Uses the naked return and forgets that ok starts as false.
func Divide(a, b int) (quotient, remainder int, ok bool) {
	if b == 0 {
		return
	}
	quotient = a / b
	remainder = a % b
	return
}
