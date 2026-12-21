package main

import "testing"

// The lamp comes out lit
func TestLit(t *testing.T) {
	check(t, "NewLitLamp().On", NewLitLamp().On, true)
}

// TurnOn is what lights it, once
func TestTurnedOnOnce(t *testing.T) {
	Presses = 0
	NewLitLamp()
	check(t, "calls to TurnOn", Presses, 1)
}
