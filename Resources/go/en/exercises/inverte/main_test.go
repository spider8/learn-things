package main

import "testing"

// No accents
func TestSimple(t *testing.T) {
	check(t, `Reverse("gopher")`, Reverse("gopher"), "rehpog")
}

// The accented letters stay whole
func TestAccents(t *testing.T) {
	check(t, `Reverse("résumé")`, Reverse("résumé"), "émusér")
}

// Spaces and emoji are runes too
func TestEmoji(t *testing.T) {
	check(t, `Reverse("hi 🐹")`, Reverse("hi 🐹"), "🐹 ih")
}

// A single letter and an empty string
func TestShort(t *testing.T) {
	check(t, `Reverse("a")`, Reverse("a"), "a")
	check(t, `Reverse("")`, Reverse(""), "")
}
