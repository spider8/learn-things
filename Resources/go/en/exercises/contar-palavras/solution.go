package main

import "strings"

// CountWords returns how many times each word, in lowercase, appears in the text.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Fields(text) {
		count[strings.ToLower(w)]++
	}
	return count
}
