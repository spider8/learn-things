package main

import "testing"

// Lados inteiros
func TestWhole(t *testing.T) {
	check(t, "Floor(3, 2)", Floor(3, 2), 13.0)
}

// Lados quebrados não perdem as casas
func TestFractional(t *testing.T) {
	check(t, "Floor(1.5, 0.5)", Floor(1.5, 0.5), 2.5)
}

// Um Square é uma Shape
func TestIsShape(t *testing.T) {
	var sh Shape = Square{Side: 4}
	check(t, "Square{Side: 4}.Area()", sh.Area(), 16.0)
}
