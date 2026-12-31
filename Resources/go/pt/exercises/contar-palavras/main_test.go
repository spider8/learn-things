package main

import "testing"

// Palavras repetidas
func TestRepeated(t *testing.T) {
	check(t, `CountWords("um dois um")`, CountWords("um dois um"), map[string]int{"um": 2, "dois": 1})
}

// Maiúsculas contam como minúsculas
func TestUppercase(t *testing.T) {
	check(t, `CountWords("Go go GO gopher")`, CountWords("Go go GO gopher"), map[string]int{"go": 3, "gopher": 1})
}

// Espaços repetidos não criam palavras vazias
func TestSpaces(t *testing.T) {
	check(t, `CountWords("  a   b  a ")`, CountWords("  a   b  a "), map[string]int{"a": 2, "b": 1})
}

// Texto vazio
func TestEmpty(t *testing.T) {
	check(t, `len(CountWords(""))`, len(CountWords("")), 0)
}

// As maiúsculas acentuadas também viram minúsculas
func TestAccents(t *testing.T) {
	check(t, `CountWords("Água água ÁGUA")`, CountWords("Água água ÁGUA"), map[string]int{"água": 3})
}
