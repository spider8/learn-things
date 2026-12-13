package main

import "testing"

// Acrescenta no fim
func TestNoFim(t *testing.T) {
	confira(t, `Adicionar([pão leite], "café")`, Adicionar([]string{"pão", "leite"}, "café"), []string{"pão", "leite", "café"})
}

// Funciona numa lista nil
func TestNil(t *testing.T) {
	confira(t, `Adicionar(nil, "café")`, Adicionar(nil, "café"), []string{"café"})
}
