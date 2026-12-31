package main

import "testing"

// Inteiros, com o menor no meio
func TestIntegers(t *testing.T) {
	low, high := Bounds([]int{7, 3, 9, 5})
	check(t, "o menor", low, 3)
	check(t, "o maior", high, 9)
}

// Todos negativos
func TestNegative(t *testing.T) {
	low, high := Bounds([]float64{-2.5, -0.5, -8})
	check(t, "o menor", low, -8.0)
	check(t, "o maior", high, -0.5)
}

// Um tipo feito a partir de float64
func TestDollars(t *testing.T) {
	low, high := Bounds([]Dollars{19.90, 4.50, 12})
	check(t, "o menor", low, Dollars(4.50))
	check(t, "o maior", high, Dollars(19.90))
}

// Um valor só, e nenhum
func TestFew(t *testing.T) {
	low, high := Bounds([]int{4})
	check(t, "o menor de um só", low, 4)
	check(t, "o maior de um só", high, 4)
	low, high = Bounds([]int{})
	check(t, "o menor de nenhum", low, 0)
	check(t, "o maior de nenhum", high, 0)
}

// Um tipo feito a partir de int
func TestAnotherType(t *testing.T) {
	type Floor int
	low, high := Bounds([]Floor{3, -1, 12})
	check(t, "o menor", low, -1)
	check(t, "o maior", high, 12)
}
