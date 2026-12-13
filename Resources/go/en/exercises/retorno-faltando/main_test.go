package main

import "testing"

// A valid number
func TestValid(t *testing.T) {
	n, err := Age("34")
	check(t, `the number from Age("34")`, n, 34)
	check(t, `the error of Age("34") is nil`, err == nil, true)
}

// Text that isn't a number returns the error
func TestInvalid(t *testing.T) {
	_, err := Age("thirty")
	check(t, `the error of Age("thirty") exists`, err != nil, true)
}
