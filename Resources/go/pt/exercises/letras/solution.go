package main

import "unicode/utf8"

// Letras devolve quantas letras (runas) o texto tem.
func Letras(s string) int {
	return utf8.RuneCountInString(s)
}
