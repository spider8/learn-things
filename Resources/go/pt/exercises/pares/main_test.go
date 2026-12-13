package main

import "testing"

// Mistura de pares e ímpares
func TestMistura(t *testing.T) {
	confira(t, "Pares([1 2 3 4 6 7])", Pares([]int{1, 2, 3, 4, 6, 7}), []int{2, 4, 6})
}

// Zero e negativos também são pares
func TestZeroENegativos(t *testing.T) {
	confira(t, "Pares([-4 -3 0 5])", Pares([]int{-4, -3, 0, 5}), []int{-4, 0})
}

// Sem pares, nada volta
func TestNenhum(t *testing.T) {
	confira(t, "len(Pares([1 3 5]))", len(Pares([]int{1, 3, 5})), 0)
}

// A slice recebida continua igual
func TestNaoMexe(t *testing.T) {
	v := []int{1, 2, 3, 4}
	Pares(v)
	confira(t, "v depois de Pares(v)", v, []int{1, 2, 3, 4})
}
