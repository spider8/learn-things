package main

import "testing"

// Números
func TestNumbers(t *testing.T) {
	check(t, "Max([3 9 4])", Max([]int{3, 9, 4}), 9)
	check(t, "Max([-1.5 -0.5])", Max([]float64{-1.5, -0.5}), -0.5)
	check(t, "Max([9 3 4])", Max([]int{9, 3, 4}), 9)
	check(t, "Max([5])", Max([]int{5}), 5)
}

// Textos, em ordem de dicionário
func TestStrings(t *testing.T) {
	check(t, "Max([banana abacaxi caju])", Max([]string{"banana", "abacaxi", "caju"}), "caju")
}

// Outros números, e um tipo feito a partir de texto
func TestOtherTypes(t *testing.T) {
	type City string
	check(t, "Max de três uint8", Max([]uint8{7, 200, 31}), 200)
	check(t, "Max de duas City", Max([]City{"Olinda", "Recife"}), "Recife")
}
