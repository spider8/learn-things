package main

import "testing"

// O triplo de um número
func TestTriple(t *testing.T) {
	check(t, "Triple(4)", Triple(4), 12)
	check(t, "Triple(-2)", Triple(-2), -6)
}

// O triplo de zero
func TestZero(t *testing.T) {
	check(t, "Triple(0)", Triple(0), 0)
}
