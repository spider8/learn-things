package main

// Esqueceu as notas fora de 0 a 100.
func Conceito(nota int) string {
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
