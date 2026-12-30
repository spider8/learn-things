package main

import "testing"

// Um título simples
func TestSimples(t *testing.T) {
	confira(t, `Slug("Aprendendo Go")`, Slug("Aprendendo Go"), "aprendendo-go")
}

// Espaços sobrando
func TestEspacos(t *testing.T) {
	confira(t, `Slug("  Aprendendo   Go Hoje ")`, Slug("  Aprendendo   Go Hoje "), "aprendendo-go-hoje")
}

// Acentos ficam
func TestAcentos(t *testing.T) {
	confira(t, `Slug("Ação e Reação")`, Slug("Ação e Reação"), "ação-e-reação")
	confira(t, `Slug("Água é Vida")`, Slug("Água é Vida"), "água-é-vida")
}

// Uma palavra só, e nenhuma
func TestPequenos(t *testing.T) {
	confira(t, `Slug("Go")`, Slug("Go"), "go")
	confira(t, `Slug("   ")`, Slug("   "), "")
}
