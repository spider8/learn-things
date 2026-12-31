package main

import "testing"

// Troca dois números
func TestSwap(t *testing.T) {
	x, y := 3, 8
	Swap(&x, &y)
	check(t, "x depois da troca", x, 8)
	check(t, "y depois da troca", y, 3)
}

// A mesma variável dos dois lados continua igual
func TestSame(t *testing.T) {
	x := 5
	Swap(&x, &x)
	check(t, "x trocado com ele mesmo", x, 5)
}
