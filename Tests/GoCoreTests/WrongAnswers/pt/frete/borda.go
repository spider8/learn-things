package main

// Soma os 15 já em 20 kg.
func Frete(peso int, cidade string) int {
	if peso <= 0 {
		return 0
	}
	valor := 25
	if cidade == "Recife" {
		valor = 10
	}
	if peso >= 20 {
		valor += 15
	}
	return valor
}
