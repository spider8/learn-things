package main

import "strings"

// Troca cada espaço por hífen: espaços repetidos viram hífens repetidos.
func Slug(titulo string) string {
	return strings.ReplaceAll(strings.ToLower(strings.TrimSpace(titulo)), " ", "-")
}
