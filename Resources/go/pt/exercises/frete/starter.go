package main

// Shipping devolve o frete em reais para um peso em kg e uma cidade.
func Shipping(weight int, city string) int {
	if weight > 0 {
		if city == "Recife" {
			if weight > 20 {
				return 25
			} else {
				return 10
			}
		} else {
			if weight > 20 {
				return 40
			} else {
				return 25
			}
		}
	} else {
		return 0
	}
}
