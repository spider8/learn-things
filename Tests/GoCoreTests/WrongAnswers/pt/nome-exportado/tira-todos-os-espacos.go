package main

import "strings"

// Clean tira os espaços das pontas e devolve o texto em minúsculas.
func Clean(text string) string {
	return strings.ToLower(strings.ReplaceAll(text, " ", ""))
}
