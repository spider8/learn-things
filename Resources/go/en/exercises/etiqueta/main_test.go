package main

import "testing"

// Three coffees
func TestThreeCoffees(t *testing.T) {
	check(t, `PriceTag("coffee", 4.5, 3)`, PriceTag("coffee", 4.5, 3), "3x coffee: $13.50")
}

// Always two decimal places, even for a round amount
func TestRoundAmount(t *testing.T) {
	check(t, `PriceTag("cake", 20, 1)`, PriceTag("cake", 20, 1), "1x cake: $20.00")
}

// Cents that get rounded
func TestRounds(t *testing.T) {
	check(t, `PriceTag("bread", 0.333, 3)`, PriceTag("bread", 0.333, 3), "3x bread: $1.00")
}
