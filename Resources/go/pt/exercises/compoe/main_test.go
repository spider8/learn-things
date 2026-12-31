package main

import "testing"

func addOne(n int) int { return n + 1 }

func double(n int) int { return n * 2 }

// Soma um e depois dobra
func TestAddThenDouble(t *testing.T) {
	check(t, "Compose(addOne, double)(5)", Compose(addOne, double)(5), 12)
}

// Na outra ordem o resultado muda
func TestDoubleThenAdd(t *testing.T) {
	check(t, "Compose(double, addOne)(5)", Compose(double, addOne)(5), 11)
}

// Funciona com funções anônimas
func TestAnonymous(t *testing.T) {
	minus3 := func(n int) int { return n - 3 }
	square := func(n int) int { return n * n }
	check(t, "Compose(minus3, square)(1)", Compose(minus3, square)(1), 4)
}

// Uma composição pode entrar em outra
func TestChained(t *testing.T) {
	quadruple := Compose(double, double)
	check(t, "Compose(quadruple, addOne)(3)", Compose(quadruple, addOne)(3), 13)
}
