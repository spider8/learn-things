package main

import "testing"

// Três cafés
func TestThreeCoffees(t *testing.T) {
	check(t, `PriceTag("café", 4.5, 3)`, PriceTag("café", 4.5, 3), "3x café: R$ 13.50")
}

// Sempre com duas casas, mesmo num valor redondo
func TestRoundAmount(t *testing.T) {
	check(t, `PriceTag("bolo", 20, 1)`, PriceTag("bolo", 20, 1), "1x bolo: R$ 20.00")
}

// Centavos que se arredondam
func TestRounds(t *testing.T) {
	check(t, `PriceTag("pão", 0.333, 3)`, PriceTag("pão", 0.333, 3), "3x pão: R$ 1.00")
}
