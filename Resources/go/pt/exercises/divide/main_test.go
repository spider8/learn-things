package main

import "testing"

// Uma divisão exata não tem resto
func TestExata(t *testing.T) {
	q, r, ok := Divide(12, 4)
	confira(t, "quociente de Divide(12, 4)", q, 3)
	confira(t, "resto de Divide(12, 4)", r, 0)
	confira(t, "ok de Divide(12, 4)", ok, true)
}

// Dezessete por cinco sobra dois
func TestComResto(t *testing.T) {
	q, r, ok := Divide(17, 5)
	confira(t, "quociente de Divide(17, 5)", q, 3)
	confira(t, "resto de Divide(17, 5)", r, 2)
	confira(t, "ok de Divide(17, 5)", ok, true)
}

// O divisor maior que o dividendo
func TestDivisorMaior(t *testing.T) {
	q, r, ok := Divide(3, 8)
	confira(t, "quociente de Divide(3, 8)", q, 0)
	confira(t, "resto de Divide(3, 8)", r, 3)
	confira(t, "ok de Divide(3, 8)", ok, true)
}

// Por zero não dá
func TestPorZero(t *testing.T) {
	q, r, ok := Divide(7, 0)
	confira(t, "quociente de Divide(7, 0)", q, 0)
	confira(t, "resto de Divide(7, 0)", r, 0)
	confira(t, "ok de Divide(7, 0)", ok, false)
}

// Um divisor negativo também divide
func TestDivisorNegativo(t *testing.T) {
	q, r, ok := Divide(12, -4)
	confira(t, "quociente de Divide(12, -4)", q, -3)
	confira(t, "resto de Divide(12, -4)", r, 0)
	confira(t, "ok de Divide(12, -4)", ok, true)
}
