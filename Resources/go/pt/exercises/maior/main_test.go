package main

import "testing"

// Uma lista comum
func TestOrdinary(t *testing.T) {
	n, ok := Largest([]int{4, 9, 2, 7})
	check(t, "Largest([4 9 2 7])", n, 9)
	check(t, "o ok de Largest([4 9 2 7])", ok, true)
}

// O maior pode ser o primeiro ou o último
func TestEnds(t *testing.T) {
	n, _ := Largest([]int{12, 3, 5})
	check(t, "Largest([12 3 5])", n, 12)
	n, _ = Largest([]int{1, 3, 50})
	check(t, "Largest([1 3 50])", n, 50)
}

// Todos negativos
func TestNegative(t *testing.T) {
	n, ok := Largest([]int{-8, -2, -5})
	check(t, "Largest([-8 -2 -5])", n, -2)
	check(t, "o ok de Largest([-8 -2 -5])", ok, true)
}

// Vazia não tem maior
func TestEmpty(t *testing.T) {
	n, ok := Largest(nil)
	check(t, "Largest(nil)", n, 0)
	check(t, "o ok de Largest(nil)", ok, false)
	n, ok = Largest([]int{})
	check(t, "Largest([])", n, 0)
	check(t, "o ok de Largest([])", ok, false)
}
