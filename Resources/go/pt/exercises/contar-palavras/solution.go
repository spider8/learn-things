package main

import "strings"

// CountWords devolve quantas vezes cada palavra, em minúsculas, aparece no texto.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Fields(text) {
		count[strings.ToLower(w)]++
	}
	return count
}
