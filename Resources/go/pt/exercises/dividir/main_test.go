package main

import "testing"

// Uma divisão comum não tem erro
func TestOrdinary(t *testing.T) {
	n, err := Divide(17, 5)
	check(t, "o resultado de Divide(17, 5)", n, 3)
	check(t, "o erro de Divide(17, 5) é nil", err == nil, true)
}

// Dividir por zero devolve um erro em vez de entrar em pânico
func TestByZero(t *testing.T) {
	n, err := Divide(8, 0)
	check(t, "o erro de Divide(8, 0) existe", err != nil, true)
	check(t, "o resultado de Divide(8, 0)", n, 0)
	if err != nil {
		check(t, "a mensagem do erro", err.Error(), "divisão por zero")
	}
}

// Zero dividido por alguma coisa ainda é zero, sem erro
func TestZeroOnTop(t *testing.T) {
	n, err := Divide(0, 4)
	check(t, "o resultado de Divide(0, 4)", n, 0)
	check(t, "o erro de Divide(0, 4) é nil", err == nil, true)
}

// Um divisor negativo não é zero
func TestNegativeDivisor(t *testing.T) {
	n, err := Divide(12, -4)
	check(t, "o resultado de Divide(12, -4)", n, -3)
	check(t, "o erro de Divide(12, -4) é nil", err == nil, true)
}
