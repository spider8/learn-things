package main

// Conceito devolve A, B, C ou D para uma nota de 0 a 100, ou "inválida".
func Conceito(nota int) string {
	if nota < 0 || nota > 100 {
		return "inválida"
	}
	switch {
	case nota >= 90:
		return "A"
	case nota >= 75:
		return "B"
	case nota >= 60:
		return "C"
	default:
		return "D"
	}
}
