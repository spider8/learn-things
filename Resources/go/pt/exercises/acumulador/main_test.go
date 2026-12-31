package main

import "testing"

// A primeira chamada soma ao valor inicial
func TestFirst(t *testing.T) {
	balance := Accumulator(10)
	check(t, "balance(5)", balance(5), 15)
}

// O total continua de uma chamada para a outra
func TestCarriesOver(t *testing.T) {
	balance := Accumulator(10)
	balance(5)
	check(t, "balance(-3) depois de balance(5)", balance(-3), 12)
	check(t, "balance(0) em seguida", balance(0), 12)
}

// Dois acumuladores não se misturam
func TestIndependent(t *testing.T) {
	a := Accumulator(0)
	b := Accumulator(100)
	a(1)
	b(1)
	check(t, "a(1) na segunda vez", a(1), 2)
	check(t, "b(1) na segunda vez", b(1), 102)
}
