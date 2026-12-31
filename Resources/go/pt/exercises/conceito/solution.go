package main

// Grade devolve A, B, C ou D para uma nota de 0 a 100, ou "inválida".
func Grade(score int) string {
	if score < 0 || score > 100 {
		return "inválida"
	}
	switch {
	case score >= 90:
		return "A"
	case score >= 75:
		return "B"
	case score >= 60:
		return "C"
	default:
		return "D"
	}
}
