package main

import "testing"

// O triplo de um número
func TestTriplo(t *testing.T) {
	confira(t, "Triplo(4)", Triplo(4), 12)
	confira(t, "Triplo(-2)", Triplo(-2), -6)
}

// O triplo de zero
func TestZero(t *testing.T) {
	confira(t, "Triplo(0)", Triplo(0), 0)
}
