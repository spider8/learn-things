package main

import "testing"

// A primeira chamada soma ao valor inicial
func TestPrimeira(t *testing.T) {
	saldo := Acumulador(10)
	confira(t, "saldo(5)", saldo(5), 15)
}

// O total continua de uma chamada para a outra
func TestContinua(t *testing.T) {
	saldo := Acumulador(10)
	saldo(5)
	confira(t, "saldo(-3) depois de saldo(5)", saldo(-3), 12)
	confira(t, "saldo(0) em seguida", saldo(0), 12)
}

// Dois acumuladores não se misturam
func TestIndependentes(t *testing.T) {
	a := Acumulador(0)
	b := Acumulador(100)
	a(1)
	b(1)
	confira(t, "a(1) na segunda vez", a(1), 2)
	confira(t, "b(1) na segunda vez", b(1), 102)
}
