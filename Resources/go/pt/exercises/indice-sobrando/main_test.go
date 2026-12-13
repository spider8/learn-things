package main

import "testing"

// Uma frase com dois espaços
func TestFrase(t *testing.T) {
	confira(t, `Espacos("pão de queijo")`, Espacos("pão de queijo"), 2)
}

// Sem espaço nenhum
func TestSemEspaco(t *testing.T) {
	confira(t, `Espacos("gopher")`, Espacos("gopher"), 0)
}

// Espaços seguidos contam um por um
func TestSeguidos(t *testing.T) {
	confira(t, `Espacos("  a  ")`, Espacos("  a  "), 4)
}

// Texto vazio
func TestVazio(t *testing.T) {
	confira(t, `Espacos("")`, Espacos(""), 0)
}
