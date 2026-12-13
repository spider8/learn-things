package main

import "testing"

// Um retângulo de 3 por 4
func TestTresPorQuatro(t *testing.T) {
	confira(t, "Area(3, 4)", Area(3, 4), 12)
}

// Um quadrado
func TestQuadrado(t *testing.T) {
	confira(t, "Area(5, 5)", Area(5, 5), 25)
}
