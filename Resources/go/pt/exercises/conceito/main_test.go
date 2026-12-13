package main

import "testing"

// Notas no meio de cada faixa
func TestFaixas(t *testing.T) {
	confira(t, "Conceito(95)", Conceito(95), "A")
	confira(t, "Conceito(80)", Conceito(80), "B")
	confira(t, "Conceito(65)", Conceito(65), "C")
	confira(t, "Conceito(30)", Conceito(30), "D")
}

// As bordas de cada faixa
func TestBordas(t *testing.T) {
	confira(t, "Conceito(90)", Conceito(90), "A")
	confira(t, "Conceito(89)", Conceito(89), "B")
	confira(t, "Conceito(75)", Conceito(75), "B")
	confira(t, "Conceito(74)", Conceito(74), "C")
	confira(t, "Conceito(60)", Conceito(60), "C")
	confira(t, "Conceito(59)", Conceito(59), "D")
}

// Zero e cem ainda valem
func TestExtremos(t *testing.T) {
	confira(t, "Conceito(0)", Conceito(0), "D")
	confira(t, "Conceito(100)", Conceito(100), "A")
}

// Fora de 0 a 100
func TestInvalida(t *testing.T) {
	confira(t, "Conceito(-1)", Conceito(-1), "inválida")
	confira(t, "Conceito(101)", Conceito(101), "inválida")
}
