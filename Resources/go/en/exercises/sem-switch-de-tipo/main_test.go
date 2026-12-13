package main

import (
	"math"
	"testing"
)

// A 2 by 3 rectangle
func TestRectangle(t *testing.T) {
	check(t, "Area(Rectangle{Width: 2, Height: 3})", Area(Rectangle{Width: 2, Height: 3}), 6.0)
}

// A circle of radius 3
func TestCircle(t *testing.T) {
	check(t, "Area(Circle{Radius: 3})", Area(Circle{Radius: 3}), math.Pi*9)
}

// Empty shapes have zero area
func TestEmpty(t *testing.T) {
	check(t, "Area(Rectangle{})", Area(Rectangle{}), 0.0)
	check(t, "Area(Circle{})", Area(Circle{}), 0.0)
}
