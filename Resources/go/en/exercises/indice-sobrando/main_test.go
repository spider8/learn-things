package main

import "testing"

// A phrase with two spaces
func TestPhrase(t *testing.T) {
	check(t, `Spaces("café au lait")`, Spaces("café au lait"), 2)
}

// No spaces at all
func TestNoSpace(t *testing.T) {
	check(t, `Spaces("gopher")`, Spaces("gopher"), 0)
}

// Consecutive spaces count one by one
func TestConsecutive(t *testing.T) {
	check(t, `Spaces("  a  ")`, Spaces("  a  "), 4)
}

// Empty string
func TestEmpty(t *testing.T) {
	check(t, `Spaces("")`, Spaces(""), 0)
}
