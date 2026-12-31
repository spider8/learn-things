package main

// Shipping devolve o frete em reais para um peso em kg e uma cidade.
func Shipping(weight int, city string) int {
	if weight <= 0 {
		return 0
	}
	cost := 25
	if city == "Recife" {
		cost = 10
	}
	if weight > 21 {
		cost += 15
	}
	return cost
}
