package main

import "testing"

// Repeated words
func TestRepeated(t *testing.T) {
	check(t, `CountWords("one two one")`, CountWords("one two one"), map[string]int{"one": 2, "two": 1})
}

// Uppercase counts as lowercase
func TestUppercase(t *testing.T) {
	check(t, `CountWords("Go go GO gopher")`, CountWords("Go go GO gopher"), map[string]int{"go": 3, "gopher": 1})
}

// Repeated spaces don't create empty words
func TestSpaces(t *testing.T) {
	check(t, `CountWords("  a   b  a ")`, CountWords("  a   b  a "), map[string]int{"a": 2, "b": 1})
}

// Empty text
func TestEmpty(t *testing.T) {
	check(t, `len(CountWords(""))`, len(CountWords("")), 0)
}

// Accented uppercase letters become lowercase too
func TestAccents(t *testing.T) {
	check(t, `CountWords("Éclair éclair ÉCLAIR")`, CountWords("Éclair éclair ÉCLAIR"), map[string]int{"éclair": 3})
}
