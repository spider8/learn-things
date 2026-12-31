package main

import "strings"

// CountWords devolve quantas vezes cada palavra, em minúsculas, aparece no texto.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Fields(text) {
		count[lower(w)]++
	}
	return count
}

func lower(s string) string {
	b := []byte(s)
	for i, c := range b {
		if c >= 'A' && c <= 'Z' {
			b[i] = c + 'a' - 'A'
		}
	}
	return string(b)
}
