package main

import "testing"

// No weight, no shipping
func TestNoWeight(t *testing.T) {
	check(t, `Shipping(0, "Recife")`, Shipping(0, "Recife"), 0)
	check(t, `Shipping(-3, "Natal")`, Shipping(-3, "Natal"), 0)
}

// Light packages
func TestLight(t *testing.T) {
	check(t, `Shipping(2, "Recife")`, Shipping(2, "Recife"), 10)
	check(t, `Shipping(2, "Natal")`, Shipping(2, "Natal"), 25)
	check(t, `Shipping(1, "Recife")`, Shipping(1, "Recife"), 10)
}

// Above 20 kg adds 15
func TestHeavy(t *testing.T) {
	check(t, `Shipping(30, "Recife")`, Shipping(30, "Recife"), 25)
	check(t, `Shipping(30, "Natal")`, Shipping(30, "Natal"), 40)
}

// Exactly 20 kg is still light
func TestEdge(t *testing.T) {
	check(t, `Shipping(20, "Natal")`, Shipping(20, "Natal"), 25)
	check(t, `Shipping(21, "Natal")`, Shipping(21, "Natal"), 40)
}
