package main

import "testing"

func somaUm(n int) int { return n + 1 }

func dobra(n int) int { return n * 2 }

// Soma um e depois dobra
func TestSomaEDobra(t *testing.T) {
	confira(t, "Compoe(somaUm, dobra)(5)", Compoe(somaUm, dobra)(5), 12)
}

// Na outra ordem o resultado muda
func TestDobraESoma(t *testing.T) {
	confira(t, "Compoe(dobra, somaUm)(5)", Compoe(dobra, somaUm)(5), 11)
}

// Funciona com funções anônimas
func TestAnonimas(t *testing.T) {
	menos3 := func(n int) int { return n - 3 }
	quadrado := func(n int) int { return n * n }
	confira(t, "Compoe(menos3, quadrado)(1)", Compoe(menos3, quadrado)(1), 4)
}

// Uma composição pode entrar em outra
func TestEncadeada(t *testing.T) {
	quadruplica := Compoe(dobra, dobra)
	confira(t, "Compoe(quadruplica, somaUm)(3)", Compoe(quadruplica, somaUm)(3), 13)
}
