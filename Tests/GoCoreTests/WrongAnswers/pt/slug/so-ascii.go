package main

import "strings"

// Slug devolve o título em minúsculas, com as palavras separadas por hífen.
func Slug(titulo string) string {
	return strings.Join(strings.Fields(minuscula(titulo)), "-")
}

func minuscula(s string) string {
	b := []byte(s)
	for i, c := range b {
		if c >= 'A' && c <= 'Z' {
			b[i] = c + 'a' - 'A'
		}
	}
	return string(b)
}
