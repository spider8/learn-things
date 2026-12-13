package main

// Frete devolve o frete em reais para um peso em kg e uma cidade.
func Frete(peso int, cidade string) int {
	if peso > 0 {
		if cidade == "Recife" {
			if peso > 20 {
				return 25
			} else {
				return 10
			}
		} else {
			if peso > 20 {
				return 40
			} else {
				return 25
			}
		}
	} else {
		return 0
	}
}
