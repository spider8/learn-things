package main

// Os casos fora de ordem: um 95 cai no B.
func Conceito(nota int) string {
	if nota < 0 || nota > 100 {
		return "inválida"
	}
	switch {
	case nota >= 75:
		return "B"
	case nota >= 90:
		return "A"
	case nota >= 60:
		return "C"
	default:
		return "D"
	}
}
