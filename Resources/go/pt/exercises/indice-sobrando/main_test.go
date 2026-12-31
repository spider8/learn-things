package main

import "testing"

// Uma frase com dois espaços
func TestPhrase(t *testing.T) {
	check(t, `Spaces("pão de queijo")`, Spaces("pão de queijo"), 2)
}

// Sem espaço nenhum
func TestNoSpace(t *testing.T) {
	check(t, `Spaces("gopher")`, Spaces("gopher"), 0)
}

// Espaços seguidos contam um por um
func TestConsecutive(t *testing.T) {
	check(t, `Spaces("  a  ")`, Spaces("  a  "), 4)
}

// Texto vazio
func TestEmpty(t *testing.T) {
	check(t, `Spaces("")`, Spaces(""), 0)
}
