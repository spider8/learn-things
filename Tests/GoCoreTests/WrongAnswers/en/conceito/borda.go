package main

// Uses > instead of >=: the scores on the edge fall into the range below.
func Grade(score int) string {
	if score < 0 || score > 100 {
		return "invalid"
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
