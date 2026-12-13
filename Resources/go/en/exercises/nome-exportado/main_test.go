package main

import "testing"

// Spaces and capital letters
func TestCleans(t *testing.T) {
	check(t, `Clean("  Hello GOPHER ")`, Clean("  Hello GOPHER "), "hello gopher")
}

// Spaces in the middle stay
func TestMiddle(t *testing.T) {
	check(t, `Clean("a  b")`, Clean("a  b"), "a  b")
}
