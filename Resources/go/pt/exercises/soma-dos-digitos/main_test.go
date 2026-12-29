package main

import "testing"

// Quatro dígitos
func TestQuatro(t *testing.T) {
	confira(t, "SomaDosDigitos(1984)", SomaDosDigitos(1984), 22)
}

// Um dígito só, e o zero
func TestUm(t *testing.T) {
	confira(t, "SomaDosDigitos(7)", SomaDosDigitos(7), 7)
	confira(t, "SomaDosDigitos(0)", SomaDosDigitos(0), 0)
}

// Zeros no meio e no fim
func TestZeros(t *testing.T) {
	confira(t, "SomaDosDigitos(5003)", SomaDosDigitos(5003), 8)
	confira(t, "SomaDosDigitos(900)", SomaDosDigitos(900), 9)
}

// Um número comprido
func TestComprido(t *testing.T) {
	confira(t, "SomaDosDigitos(999999999999)", SomaDosDigitos(999999999999), 108)
}
