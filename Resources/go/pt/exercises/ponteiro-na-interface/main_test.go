package main

import "testing"

// A lâmpada sai acesa
func TestLit(t *testing.T) {
	check(t, "NewLitLamp().On", NewLitLamp().On, true)
}

// Quem acende é TurnOn, uma vez
func TestTurnedOnOnce(t *testing.T) {
	Presses = 0
	NewLitLamp()
	check(t, "as chamadas de TurnOn", Presses, 1)
}
