package main

import "testing"

// Em ordem crescente
func TestCrescente(t *testing.T) {
	confira(t, "Amplitude(3, 10)", Amplitude(3, 10), 7)
}

// A ordem dos argumentos não importa
func TestDecrescente(t *testing.T) {
	confira(t, "Amplitude(10, 3)", Amplitude(10, 3), 7)
}

// Números negativos
func TestNegativos(t *testing.T) {
	confira(t, "Amplitude(-5, 5)", Amplitude(-5, 5), 10)
}

// Dois números iguais
func TestIguais(t *testing.T) {
	confira(t, "Amplitude(4, 4)", Amplitude(4, 4), 0)
}
