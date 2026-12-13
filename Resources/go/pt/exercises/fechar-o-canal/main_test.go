package main

import "testing"

// Os quatro primeiros
func TestQuatro(t *testing.T) {
	confira(t, "Quadrados(4)", Quadrados(4), []int{1, 4, 9, 16})
}

// Nenhum
func TestZero(t *testing.T) {
	confira(t, "len(Quadrados(0))", len(Quadrados(0)), 0)
}
