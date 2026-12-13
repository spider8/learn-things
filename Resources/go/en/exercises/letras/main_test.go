package main

import "testing"

// Without accents, letters and bytes match
func TestNoAccents(t *testing.T) {
	check(t, `Letters("gopher")`, Letters("gopher"), 6)
}

// Accented letters count once
func TestAccents(t *testing.T) {
	check(t, `Letters("résumé")`, Letters("résumé"), 6)
}

// An emoji is a single rune
func TestEmoji(t *testing.T) {
	check(t, `Letters("hi 🐹")`, Letters("hi 🐹"), 4)
}

// Empty string
func TestEmpty(t *testing.T) {
	check(t, `Letters("")`, Letters(""), 0)
}
