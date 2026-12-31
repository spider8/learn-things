package main

import "testing"

// Acrescenta no fim
func TestAtTheEnd(t *testing.T) {
	check(t, `Add([pão leite], "café")`, Add([]string{"pão", "leite"}, "café"), []string{"pão", "leite", "café"})
}

// Funciona numa lista nil
func TestNil(t *testing.T) {
	check(t, `Add(nil, "café")`, Add(nil, "café"), []string{"café"})
}
