package main

import "unicode/utf8"

// Letters devolve quantas letras (runas) o texto tem.
func Letters(s string) int {
	return utf8.RuneCountInString(s)
}
