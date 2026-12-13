package main

import "testing"

// Lados inteiros
func TestInteiros(t *testing.T) {
	confira(t, "Piso(3, 2)", Piso(3, 2), 13.0)
}

// Lados quebrados não perdem as casas
func TestQuebrados(t *testing.T) {
	confira(t, "Piso(1.5, 0.5)", Piso(1.5, 0.5), 2.5)
}

// Um Quadrado é uma Forma
func TestEhForma(t *testing.T) {
	var f Forma = Quadrado{Lado: 4}
	confira(t, "Quadrado{Lado: 4}.Area()", f.Area(), 16.0)
}
