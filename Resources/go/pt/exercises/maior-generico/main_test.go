package main

import "testing"

// Números
func TestNumeros(t *testing.T) {
	confira(t, "Maior([3 9 4])", Maior([]int{3, 9, 4}), 9)
	confira(t, "Maior([-1.5 -0.5])", Maior([]float64{-1.5, -0.5}), -0.5)
	confira(t, "Maior([9 3 4])", Maior([]int{9, 3, 4}), 9)
	confira(t, "Maior([5])", Maior([]int{5}), 5)
}

// Textos, em ordem de dicionário
func TestTextos(t *testing.T) {
	confira(t, "Maior([banana abacaxi caju])", Maior([]string{"banana", "abacaxi", "caju"}), "caju")
}
