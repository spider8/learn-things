package main

import "testing"

// Um título simples
func TestSimple(t *testing.T) {
	check(t, `Slug("Aprendendo Go")`, Slug("Aprendendo Go"), "aprendendo-go")
}

// Espaços sobrando
func TestSpaces(t *testing.T) {
	check(t, `Slug("  Aprendendo   Go Hoje ")`, Slug("  Aprendendo   Go Hoje "), "aprendendo-go-hoje")
}

// Acentos ficam
func TestAccents(t *testing.T) {
	check(t, `Slug("Ação e Reação")`, Slug("Ação e Reação"), "ação-e-reação")
	check(t, `Slug("Água é Vida")`, Slug("Água é Vida"), "água-é-vida")
}

// Uma palavra só, e nenhuma
func TestSmall(t *testing.T) {
	check(t, `Slug("Go")`, Slug("Go"), "go")
	check(t, `Slug("   ")`, Slug("   "), "")
}
