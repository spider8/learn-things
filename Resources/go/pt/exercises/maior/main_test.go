package main

import "testing"

// Uma lista comum
func TestComum(t *testing.T) {
	n, ok := Maior([]int{4, 9, 2, 7})
	confira(t, "Maior([4 9 2 7])", n, 9)
	confira(t, "o ok de Maior([4 9 2 7])", ok, true)
}

// O maior pode ser o primeiro ou o último
func TestPontas(t *testing.T) {
	n, _ := Maior([]int{12, 3, 5})
	confira(t, "Maior([12 3 5])", n, 12)
	n, _ = Maior([]int{1, 3, 50})
	confira(t, "Maior([1 3 50])", n, 50)
}

// Todos negativos
func TestNegativos(t *testing.T) {
	n, ok := Maior([]int{-8, -2, -5})
	confira(t, "Maior([-8 -2 -5])", n, -2)
	confira(t, "o ok de Maior([-8 -2 -5])", ok, true)
}

// Vazia não tem maior
func TestVazia(t *testing.T) {
	n, ok := Maior(nil)
	confira(t, "Maior(nil)", n, 0)
	confira(t, "o ok de Maior(nil)", ok, false)
	n, ok = Maior([]int{})
	confira(t, "Maior([])", n, 0)
	confira(t, "o ok de Maior([])", ok, false)
}
