package main

import "testing"

// Sem peso, sem frete
func TestSemPeso(t *testing.T) {
	confira(t, `Frete(0, "Recife")`, Frete(0, "Recife"), 0)
	confira(t, `Frete(-3, "Natal")`, Frete(-3, "Natal"), 0)
}

// Pacotes leves
func TestLeve(t *testing.T) {
	confira(t, `Frete(2, "Recife")`, Frete(2, "Recife"), 10)
	confira(t, `Frete(2, "Natal")`, Frete(2, "Natal"), 25)
	confira(t, `Frete(1, "Recife")`, Frete(1, "Recife"), 10)
}

// Acima de 20 kg soma 15
func TestPesado(t *testing.T) {
	confira(t, `Frete(30, "Recife")`, Frete(30, "Recife"), 25)
	confira(t, `Frete(30, "Natal")`, Frete(30, "Natal"), 40)
}

// Exatamente 20 kg ainda é leve
func TestBorda(t *testing.T) {
	confira(t, `Frete(20, "Natal")`, Frete(20, "Natal"), 25)
	confira(t, `Frete(21, "Natal")`, Frete(21, "Natal"), 40)
}
