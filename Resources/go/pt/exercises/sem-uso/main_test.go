package main

import "testing"

// Um retângulo de 3 por 4
func TestThreeByFour(t *testing.T) {
	check(t, "Area(3, 4)", Area(3, 4), 12)
}

// Um quadrado
func TestSquare(t *testing.T) {
	check(t, "Area(5, 5)", Area(5, 5), 25)
}
