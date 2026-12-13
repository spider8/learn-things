package main

import "testing"

// Espaços e maiúsculas
func TestLimpa(t *testing.T) {
	confira(t, `Limpar("  Olá GOPHER ")`, Limpar("  Olá GOPHER "), "olá gopher")
}

// Espaços do meio ficam
func TestMeio(t *testing.T) {
	confira(t, `Limpar("a  b")`, Limpar("a  b"), "a  b")
}
