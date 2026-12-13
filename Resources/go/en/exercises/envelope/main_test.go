package main

import "testing"

// An address with a number
func TestWithNumber(t *testing.T) {
	ana := Recipient{
		Name:    "Ana Souza",
		Address: Address{Street: "Aurora Street", Number: 52, City: "Recife"},
	}
	check(t, "ana.Envelope()", ana.Envelope(), "Ana Souza\n52 Aurora Street\nRecife")
}

// Without a number, only the street
func TestWithoutNumber(t *testing.T) {
	farm := Recipient{
		Name:    "Boa Vista Farm",
		Address: Address{Street: "Mill Road", City: "Gravatá"},
	}
	check(t, "farm.Envelope()", farm.Envelope(), "Boa Vista Farm\nMill Road\nGravatá")
}
