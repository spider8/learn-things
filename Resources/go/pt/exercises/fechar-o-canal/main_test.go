package main

import "testing"

// Os quatro primeiros
func TestFour(t *testing.T) {
	check(t, "Squares(4)", Squares(4), []int{1, 4, 9, 16})
}

// Nenhum
func TestZero(t *testing.T) {
	check(t, "len(Squares(0))", len(Squares(0)), 0)
}
