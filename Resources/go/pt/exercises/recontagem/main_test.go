package main

import "testing"

// Cinco acertos e dois erros
func TestCincoEDois(t *testing.T) {
	confira(t, "Pontos(5, 2)", Pontos(5, 2), 13)
}

// Sem erros, só os acertos contam
func TestSemErros(t *testing.T) {
	confira(t, "Pontos(4, 0)", Pontos(4, 0), 12)
}

// Os pontos podem ficar negativos
func TestNegativo(t *testing.T) {
	confira(t, "Pontos(0, 3)", Pontos(0, 3), -3)
}
