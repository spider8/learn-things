package main

import "testing"

// Em ordem crescente
func TestAscending(t *testing.T) {
	check(t, "Spread(3, 10)", Spread(3, 10), 7)
}

// A ordem dos argumentos não importa
func TestDescending(t *testing.T) {
	check(t, "Spread(10, 3)", Spread(10, 3), 7)
}

// Números negativos
func TestNegatives(t *testing.T) {
	check(t, "Spread(-5, 5)", Spread(-5, 5), 10)
}

// Dois números iguais
func TestEqual(t *testing.T) {
	check(t, "Spread(4, 4)", Spread(4, 4), 0)
}
