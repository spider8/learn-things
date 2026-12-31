package main

import "testing"

// Espaços e maiúsculas
func TestCleans(t *testing.T) {
	check(t, `Clean("  Olá GOPHER ")`, Clean("  Olá GOPHER "), "olá gopher")
}

// Espaços do meio ficam
func TestMiddle(t *testing.T) {
	check(t, `Clean("a  b")`, Clean("a  b"), "a  b")
}
