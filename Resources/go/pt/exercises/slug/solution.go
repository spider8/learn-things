package main

import "strings"

// Slug devolve o título em minúsculas, com as palavras separadas por hífen.
func Slug(titulo string) string {
	return strings.Join(strings.Fields(strings.ToLower(titulo)), "-")
}
