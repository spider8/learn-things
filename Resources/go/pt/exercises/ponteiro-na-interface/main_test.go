package main

import "testing"

// A lâmpada sai acesa
func TestAcesa(t *testing.T) {
	confira(t, "NovaLigada().Acesa", NovaLigada().Acesa, true)
}

// Quem acende é Ligar, uma vez
func TestQuemLiga(t *testing.T) {
	Acionamentos = 0
	NovaLigada()
	confira(t, "as chamadas de Ligar", Acionamentos, 1)
}
