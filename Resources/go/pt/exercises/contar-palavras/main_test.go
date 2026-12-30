package main

import "testing"

// Palavras repetidas
func TestRepetidas(t *testing.T) {
	confira(t, `ContarPalavras("um dois um")`, ContarPalavras("um dois um"), map[string]int{"um": 2, "dois": 1})
}

// Maiúsculas contam como minúsculas
func TestMaiusculas(t *testing.T) {
	confira(t, `ContarPalavras("Go go GO gopher")`, ContarPalavras("Go go GO gopher"), map[string]int{"go": 3, "gopher": 1})
}

// Espaços repetidos não criam palavras vazias
func TestEspacos(t *testing.T) {
	confira(t, `ContarPalavras("  a   b  a ")`, ContarPalavras("  a   b  a "), map[string]int{"a": 2, "b": 1})
}

// Texto vazio
func TestVazio(t *testing.T) {
	confira(t, `len(ContarPalavras(""))`, len(ContarPalavras("")), 0)
}

// As maiúsculas acentuadas também viram minúsculas
func TestAcentos(t *testing.T) {
	confira(t, `ContarPalavras("Água água ÁGUA")`, ContarPalavras("Água água ÁGUA"), map[string]int{"água": 3})
}
