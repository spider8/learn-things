package main

// Frete devolve o frete em reais para um peso em kg e uma cidade.
func Frete(peso int, cidade string) int {
	if peso <= 0 {
		return 0
	}
	valor := 25
	if cidade == "Recife" {
		valor = 10
	}
	if peso > 20 {
		valor += 15
	}
	return valor
}
