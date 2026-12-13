package main

import "testing"

// Greets Ana
func TestAna(t *testing.T) {
	check(t, `Greeting("Ana")`, Greeting("Ana"), "Hello, Ana!")
}

// Works with any name
func TestAnotherName(t *testing.T) {
	check(t, `Greeting("Gopher")`, Greeting("Gopher"), "Hello, Gopher!")
}

// An empty name still gets the comma and the exclamation mark
func TestEmpty(t *testing.T) {
	check(t, `Greeting("")`, Greeting(""), "Hello, !")
}
