package main

import "testing"

// A lâmpada sai acesa
func TestAcesa(t *testing.T) {
	confira(t, "NovaLigada().Acesa", NovaLigada().Acesa, true)
}
