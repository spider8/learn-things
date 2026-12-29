package main

import (
	"fmt"
	"testing"
)

// Só os que aparecem de novo, uma vez cada
func TestRepetidos(t *testing.T) {
	confira(t, "Repetidos", fmt.Sprint(Repetidos([]string{"pão", "café", "pão", "bolo", "café", "pão"})), "[café pão]")
}

// Em ordem alfabética, seja qual for a ordem de chegada
func TestOrdem(t *testing.T) {
	itens := []string{"uva", "pera", "maçã", "figo", "caju", "uva", "pera", "maçã", "figo", "caju"}
	for range 5 {
		confira(t, "Repetidos", fmt.Sprint(Repetidos(itens)), "[caju figo maçã pera uva]")
	}
}

// Sem repetição, e a lista vazia
func TestNenhum(t *testing.T) {
	confira(t, "quantos, sem repetição", len(Repetidos([]string{"a", "b", "c"})), 0)
	confira(t, "quantos, com a lista vazia", len(Repetidos(nil)), 0)
}
