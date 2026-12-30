package main

import "testing"

// Uma divisão comum não tem erro
func TestComum(t *testing.T) {
	n, err := Dividir(17, 5)
	confira(t, "o resultado de Dividir(17, 5)", n, 3)
	confira(t, "o erro de Dividir(17, 5) é nil", err == nil, true)
}

// Dividir por zero devolve um erro em vez de entrar em pânico
func TestPorZero(t *testing.T) {
	n, err := Dividir(8, 0)
	confira(t, "o erro de Dividir(8, 0) existe", err != nil, true)
	confira(t, "o resultado de Dividir(8, 0)", n, 0)
	if err != nil {
		confira(t, "a mensagem do erro", err.Error(), "divisão por zero")
	}
}

// Zero dividido por alguma coisa ainda é zero, sem erro
func TestZeroEmCima(t *testing.T) {
	n, err := Dividir(0, 4)
	confira(t, "o resultado de Dividir(0, 4)", n, 0)
	confira(t, "o erro de Dividir(0, 4) é nil", err == nil, true)
}

// Um divisor negativo não é zero
func TestDivisorNegativo(t *testing.T) {
	n, err := Dividir(12, -4)
	confira(t, "o resultado de Dividir(12, -4)", n, -3)
	confira(t, "o erro de Dividir(12, -4) é nil", err == nil, true)
}
