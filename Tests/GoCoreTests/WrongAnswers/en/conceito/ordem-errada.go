package main

// The cases are out of order: a 95 lands on B.
func Grade(score int) string {
	if score < 0 || score > 100 {
		return "invalid"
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
