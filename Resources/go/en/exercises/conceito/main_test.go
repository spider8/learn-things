package main

import "testing"

// Scores in the middle of each range
func TestRanges(t *testing.T) {
	check(t, "Grade(95)", Grade(95), "A")
	check(t, "Grade(80)", Grade(80), "B")
	check(t, "Grade(65)", Grade(65), "C")
	check(t, "Grade(30)", Grade(30), "D")
}

// The edges of each range
func TestEdges(t *testing.T) {
	check(t, "Grade(90)", Grade(90), "A")
	check(t, "Grade(89)", Grade(89), "B")
	check(t, "Grade(75)", Grade(75), "B")
	check(t, "Grade(74)", Grade(74), "C")
	check(t, "Grade(60)", Grade(60), "C")
	check(t, "Grade(59)", Grade(59), "D")
}

// Zero and one hundred are still valid
func TestExtremes(t *testing.T) {
	check(t, "Grade(0)", Grade(0), "D")
	check(t, "Grade(100)", Grade(100), "A")
}

// Outside 0 to 100
func TestInvalid(t *testing.T) {
	check(t, "Grade(-1)", Grade(-1), "invalid")
	check(t, "Grade(101)", Grade(101), "invalid")
}
