package main

import (
	"math"
	"testing"
)

// Um retângulo de 2 por 3
func TestRetangulo(t *testing.T) {
	confira(t, "Area(Retangulo{Largura: 2, Altura: 3})", Area(Retangulo{Largura: 2, Altura: 3}), 6.0)
}

// Um círculo de raio 3
func TestCirculo(t *testing.T) {
	confira(t, "Area(Circulo{Raio: 3})", Area(Circulo{Raio: 3}), math.Pi*9)
}

// Formas vazias têm área zero
func TestVazias(t *testing.T) {
	confira(t, "Area(Retangulo{})", Area(Retangulo{}), 0.0)
	confira(t, "Area(Circulo{})", Area(Circulo{}), 0.0)
}
