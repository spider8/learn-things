package main

import "strings"

// Forgets to merge uppercase and lowercase.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Fields(text) {
		count[w]++
	}
	return count
}
