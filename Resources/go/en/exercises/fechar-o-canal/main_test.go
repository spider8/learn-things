package main

import "testing"

// The first four
func TestFour(t *testing.T) {
	check(t, "Squares(4)", Squares(4), []int{1, 4, 9, 16})
}

// None
func TestZero(t *testing.T) {
	check(t, "len(Squares(0))", len(Squares(0)), 0)
}
