package main

import (
	"fmt"
	"testing"
)

// Divisíveis por 4 e não por 100
func TestComuns(t *testing.T) {
	casos := []struct {
		ano   int
		quero bool
	}{
		{2024, true},
		{1996, true},
		{2023, false},
		{2019, false},
	}
	for _, c := range casos {
		confira(t, fmt.Sprintf("Bissexto(%d)", c.ano), Bissexto(c.ano), c.quero)
	}
}

// Os séculos
func TestSeculos(t *testing.T) {
	casos := []struct {
		ano   int
		quero bool
	}{
		{1900, false},
		{2100, false},
		{2000, true},
		{1600, true},
	}
	for _, c := range casos {
		confira(t, fmt.Sprintf("Bissexto(%d)", c.ano), Bissexto(c.ano), c.quero)
	}
}
