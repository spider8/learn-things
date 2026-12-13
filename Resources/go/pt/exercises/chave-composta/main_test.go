package main

import "testing"

// Marca uma casa
func TestMarca(t *testing.T) {
	tab := Tabuleiro{}
	Marcar(tab, 1, 2, "X")
	confira(t, "a casa (1, 2)", tab[[2]int{1, 2}], "X")
	confira(t, "casas marcadas", len(tab), 1)
}

// Marcar de novo troca a jogada
func TestTroca(t *testing.T) {
	tab := Tabuleiro{}
	Marcar(tab, 0, 0, "X")
	Marcar(tab, 0, 0, "O")
	confira(t, "a casa (0, 0)", tab[[2]int{0, 0}], "O")
	confira(t, "casas marcadas", len(tab), 1)
}
