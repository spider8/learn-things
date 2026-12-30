package main

import "testing"

// A simple title
func TestSimple(t *testing.T) {
	check(t, `Slug("Learning Go")`, Slug("Learning Go"), "learning-go")
}

// Extra spaces
func TestSpaces(t *testing.T) {
	check(t, `Slug("  Learning   Go Today ")`, Slug("  Learning   Go Today "), "learning-go-today")
}

// Accents stay
func TestAccents(t *testing.T) {
	check(t, `Slug("Café Crème Recipes")`, Slug("Café Crème Recipes"), "café-crème-recipes")
	check(t, `Slug("Éclair Recipes")`, Slug("Éclair Recipes"), "éclair-recipes")
}

// A single word, and none
func TestSmall(t *testing.T) {
	check(t, `Slug("Go")`, Slug("Go"), "go")
	check(t, `Slug("   ")`, Slug("   "), "")
}
