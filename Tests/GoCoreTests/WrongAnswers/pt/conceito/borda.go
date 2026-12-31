package main

// Usa > em vez de >=: as notas na borda caem na faixa de baixo.
func Grade(score int) string {
	if score < 0 || score > 100 {
		return "inválida"
	}
	switch {
	case score > 90:
		return "A"
	case score > 75:
		return "B"
	case score > 60:
		return "C"
	default:
		return "D"
	}
}
