package main

// Usa > em vez de >=: as notas na borda caem na faixa de baixo.
func Conceito(nota int) string {
	if nota < 0 || nota > 100 {
		return "inválida"
	}
	switch {
	case nota > 90:
		return "A"
	case nota > 75:
		return "B"
	case nota > 60:
		return "C"
	default:
		return "D"
	}
}
