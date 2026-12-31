package main

import "testing"

// Um endereço com número
func TestWithNumber(t *testing.T) {
	ana := Recipient{
		Name:    "Ana Souza",
		Address: Address{Street: "Rua da Aurora", Number: 52, City: "Recife"},
	}
	check(t, "ana.Envelope()", ana.Envelope(), "Ana Souza\nRua da Aurora, 52\nRecife")
}

// Sem número, vai s/n
func TestWithoutNumber(t *testing.T) {
	farm := Recipient{
		Name:    "Sítio Boa Vista",
		Address: Address{Street: "Estrada do Engenho", City: "Gravatá"},
	}
	check(t, "farm.Envelope()", farm.Envelope(), "Sítio Boa Vista\nEstrada do Engenho, s/n\nGravatá")
}
