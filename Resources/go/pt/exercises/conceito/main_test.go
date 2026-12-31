package main

import "testing"

// Notas no meio de cada faixa
func TestRanges(t *testing.T) {
	check(t, "Grade(95)", Grade(95), "A")
	check(t, "Grade(80)", Grade(80), "B")
	check(t, "Grade(65)", Grade(65), "C")
	check(t, "Grade(30)", Grade(30), "D")
}

// As bordas de cada faixa
func TestEdges(t *testing.T) {
	check(t, "Grade(90)", Grade(90), "A")
	check(t, "Grade(89)", Grade(89), "B")
	check(t, "Grade(75)", Grade(75), "B")
	check(t, "Grade(74)", Grade(74), "C")
	check(t, "Grade(60)", Grade(60), "C")
	check(t, "Grade(59)", Grade(59), "D")
}

// Zero e cem ainda valem
func TestExtremes(t *testing.T) {
	check(t, "Grade(0)", Grade(0), "D")
	check(t, "Grade(100)", Grade(100), "A")
}

// Fora de 0 a 100
func TestInvalid(t *testing.T) {
	check(t, "Grade(-1)", Grade(-1), "inválida")
	check(t, "Grade(101)", Grade(101), "inválida")
}
