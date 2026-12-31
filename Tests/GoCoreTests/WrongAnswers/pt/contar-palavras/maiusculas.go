package main

import "strings"

// Esquece de juntar maiúsculas e minúsculas.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Fields(text) {
		count[w]++
	}
	return count
}
