package main

import (
	"fmt"
	"testing"
)

// Só os que aparecem de novo, uma vez cada
func TestRepeated(t *testing.T) {
	check(t, "Repeated", fmt.Sprint(Repeated([]string{"pão", "café", "pão", "bolo", "café", "pão"})), "[café pão]")
}

// Em ordem alfabética, seja qual for a ordem de chegada
func TestOrder(t *testing.T) {
	items := []string{"uva", "pera", "maçã", "figo", "caju", "uva", "pera", "maçã", "figo", "caju"}
	for range 5 {
		check(t, "Repeated", fmt.Sprint(Repeated(items)), "[caju figo maçã pera uva]")
	}
}

// Sem repetição, e a lista vazia
func TestNone(t *testing.T) {
	check(t, "quantos, sem repetição", len(Repeated([]string{"a", "b", "c"})), 0)
	check(t, "quantos, com a lista vazia", len(Repeated(nil)), 0)
}
