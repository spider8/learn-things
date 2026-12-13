package main

import "strings"

// Splitting on a single space creates empty words when spaces repeat.
func CountWords(text string) map[string]int {
	count := map[string]int{}
	for _, w := range strings.Split(text, " ") {
		count[strings.ToLower(w)]++
	}
	return count
}
