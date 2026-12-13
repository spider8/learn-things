package main

import "testing"

// Três incrementos
func TestConta(t *testing.T) {
	var c Contador
	c.Incrementar()
	c.Incrementar()
	c.Incrementar()
	confira(t, "o valor depois de três incrementos", c.Valor(), 3)
}

// Zerar volta ao começo
func TestZera(t *testing.T) {
	var c Contador
	c.Incrementar()
	c.Zerar()
	c.Incrementar()
	confira(t, "o valor depois de zerar e incrementar", c.Valor(), 1)
}

// Dois contadores não se misturam
func TestSeparados(t *testing.T) {
	var a, b Contador
	a.Incrementar()
	a.Incrementar()
	b.Incrementar()
	confira(t, "a.Valor()", a.Valor(), 2)
	confira(t, "b.Valor()", b.Valor(), 1)
}
