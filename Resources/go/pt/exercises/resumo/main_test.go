package main

import "testing"

// A Ana fez três pedidos
func TestAna(t *testing.T) {
	confira(t, `Resumo("Ana", 3)`, Resumo("Ana", 3), "Ana fez 3 pedidos")
}

// Números grandes
func TestMuitos(t *testing.T) {
	confira(t, `Resumo("Loja Centro", 1200)`, Resumo("Loja Centro", 1200), "Loja Centro fez 1200 pedidos")
}
