package main

// Os casos fora de ordem: um 95 cai no B.
func Grade(score int) string {
	if score < 0 || score > 100 {
		return "inválida"
	}
	switch {
	case score >= 75:
		return "B"
	case score >= 90:
		return "A"
	case score >= 60:
		return "C"
	default:
		return "D"
	}
}
