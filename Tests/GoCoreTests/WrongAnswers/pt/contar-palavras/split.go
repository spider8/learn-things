package main

import "strings"

// Split por um espaço cria palavras vazias quando há espaços repetidos.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Split(text, " ") {
		count[strings.ToLower(w)]++
	}
	return count
}
