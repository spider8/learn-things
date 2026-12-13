package main

import "testing"

// Troca dois números
func TestTroca(t *testing.T) {
	x, y := 3, 8
	Trocar(&x, &y)
	confira(t, "x depois da troca", x, 8)
	confira(t, "y depois da troca", y, 3)
}

// A mesma variável dos dois lados continua igual
func TestMesma(t *testing.T) {
	x := 5
	Trocar(&x, &x)
	confira(t, "x trocado com ele mesmo", x, 5)
}
