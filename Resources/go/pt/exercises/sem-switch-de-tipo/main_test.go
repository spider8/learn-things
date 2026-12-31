package main

import (
	"math"
	"testing"
)

// Um retângulo de 2 por 3
func TestRectangle(t *testing.T) {
	check(t, "Area(Rectangle{Width: 2, Height: 3})", Area(Rectangle{Width: 2, Height: 3}), 6.0)
}

// Um círculo de raio 3
func TestCircle(t *testing.T) {
	check(t, "Area(Circle{Radius: 3})", Area(Circle{Radius: 3}), math.Pi*9)
}

// Formas vazias têm área zero
func TestEmpty(t *testing.T) {
	check(t, "Area(Rectangle{})", Area(Rectangle{}), 0.0)
	check(t, "Area(Circle{})", Area(Circle{}), 0.0)
}
