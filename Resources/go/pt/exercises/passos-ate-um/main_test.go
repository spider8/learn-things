package main

import "testing"

// O 1 já chegou
func TestUm(t *testing.T) {
	confira(t, "Passos(1)", Passos(1), 0)
}

// 6, 3, 10, 5, 16, 8, 4, 2, 1
func TestSeis(t *testing.T) {
	confira(t, "Passos(6)", Passos(6), 8)
}

// Uma potência de 2 só divide
func TestPotencia(t *testing.T) {
	confira(t, "Passos(64)", Passos(64), 6)
}

// O 27 sobe muito antes de descer
func TestVinteESete(t *testing.T) {
	confira(t, "Passos(27)", Passos(27), 111)
}

// Zero e negativos não dão passo nenhum
func TestMenoresQueDois(t *testing.T) {
	confira(t, "Passos(0)", Passos(0), 0)
	confira(t, "Passos(-4)", Passos(-4), 0)
}
