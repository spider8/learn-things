package main

import "testing"

// A Ana fez três pedidos
func TestAna(t *testing.T) {
	check(t, `Summary("Ana", 3)`, Summary("Ana", 3), "Ana fez 3 pedidos")
}

// Números grandes
func TestMany(t *testing.T) {
	check(t, `Summary("Loja Centro", 1200)`, Summary("Loja Centro", 1200), "Loja Centro fez 1200 pedidos")
}
