package main

import "unicode/utf8"

// Letters returns how many letters (runes) the string has.
func Letters(s string) int {
	return utf8.RuneCountInString(s)
}
