package main

import "testing"

// Uma divisão exata não tem resto
func TestExact(t *testing.T) {
	q, r, ok := Divide(12, 4)
	check(t, "quociente de Divide(12, 4)", q, 3)
	check(t, "resto de Divide(12, 4)", r, 0)
	check(t, "ok de Divide(12, 4)", ok, true)
}

// Dezessete por cinco sobra dois
func TestWithRemainder(t *testing.T) {
	q, r, ok := Divide(17, 5)
	check(t, "quociente de Divide(17, 5)", q, 3)
	check(t, "resto de Divide(17, 5)", r, 2)
	check(t, "ok de Divide(17, 5)", ok, true)
}

// O divisor maior que o dividendo
func TestLargerDivisor(t *testing.T) {
	q, r, ok := Divide(3, 8)
	check(t, "quociente de Divide(3, 8)", q, 0)
	check(t, "resto de Divide(3, 8)", r, 3)
	check(t, "ok de Divide(3, 8)", ok, true)
}

// Por zero não dá
func TestByZero(t *testing.T) {
	q, r, ok := Divide(7, 0)
	check(t, "quociente de Divide(7, 0)", q, 0)
	check(t, "resto de Divide(7, 0)", r, 0)
	check(t, "ok de Divide(7, 0)", ok, false)
}

// Um divisor negativo também divide
func TestNegativeDivisor(t *testing.T) {
	q, r, ok := Divide(12, -4)
	check(t, "quociente de Divide(12, -4)", q, -3)
	check(t, "resto de Divide(12, -4)", r, 0)
	check(t, "ok de Divide(12, -4)", ok, true)
}
