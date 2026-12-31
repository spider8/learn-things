package main

import "testing"

// Mistura de pares e ímpares
func TestMix(t *testing.T) {
	check(t, "Evens([1 2 3 4 6 7])", Evens([]int{1, 2, 3, 4, 6, 7}), []int{2, 4, 6})
}

// Zero e negativos também são pares
func TestZeroAndNegatives(t *testing.T) {
	check(t, "Evens([-4 -3 0 5])", Evens([]int{-4, -3, 0, 5}), []int{-4, 0})
}

// Sem pares, nada volta
func TestNone(t *testing.T) {
	check(t, "len(Evens([1 3 5]))", len(Evens([]int{1, 3, 5})), 0)
}

// A slice recebida continua igual
func TestUntouched(t *testing.T) {
	v := []int{1, 2, 3, 4}
	Evens(v)
	check(t, "v depois de Evens(v)", v, []int{1, 2, 3, 4})
}

// Mexer no resultado não muda a slice recebida, nem quando todos são pares
func TestNewSlice(t *testing.T) {
	v := []int{2, 4, 6}
	evens := Evens(v)
	check(t, "Evens([2 4 6])", evens, []int{2, 4, 6})
	for i := range evens {
		evens[i] = 0
	}
	check(t, "v depois de zerar o resultado", v, []int{2, 4, 6})
}
