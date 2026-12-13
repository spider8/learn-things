package main

import "testing"

// O dobro passa de 100
func TestAlta(t *testing.T) {
	confira(t, "Faixa(70)", Faixa(70), "alta 140")
}

// O dobro fica abaixo de 100
func TestNormal(t *testing.T) {
	confira(t, "Faixa(30)", Faixa(30), "normal 60")
}

// Exatamente 100 não passa
func TestBorda(t *testing.T) {
	confira(t, "Faixa(50)", Faixa(50), "normal 100")
}
