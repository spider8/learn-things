package main

import "testing"

// A 3 by 4 rectangle
func TestThreeByFour(t *testing.T) {
	check(t, "Area(3, 4)", Area(3, 4), 12)
}

// A square
func TestSquare(t *testing.T) {
	check(t, "Area(5, 5)", Area(5, 5), 25)
}
