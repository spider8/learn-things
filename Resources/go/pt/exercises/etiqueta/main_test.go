package main

import "testing"

// Três cafés
func TestTresCafes(t *testing.T) {
	confira(t, `Etiqueta("café", 4.5, 3)`, Etiqueta("café", 4.5, 3), "3x café: R$ 13.50")
}

// Sempre com duas casas, mesmo num valor redondo
func TestValorRedondo(t *testing.T) {
	confira(t, `Etiqueta("bolo", 20, 1)`, Etiqueta("bolo", 20, 1), "1x bolo: R$ 20.00")
}

// Centavos que se arredondam
func TestArredonda(t *testing.T) {
	confira(t, `Etiqueta("pão", 0.333, 3)`, Etiqueta("pão", 0.333, 3), "3x pão: R$ 1.00")
}
