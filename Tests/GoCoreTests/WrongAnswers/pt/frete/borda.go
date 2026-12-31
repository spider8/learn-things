package main

// Soma os 15 já em 20 kg.
func Shipping(weight int, city string) int {
	if weight <= 0 {
		return 0
	}
	cost := 25
	if city == "Recife" {
		cost = 10
	}
	if weight >= 20 {
		cost += 15
	}
	return cost
}
