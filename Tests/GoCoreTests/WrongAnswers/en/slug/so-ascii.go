package main

import "strings"

// Slug returns the title in lowercase, with the words separated by hyphens.
func Slug(title string) string {
	return strings.Join(strings.Fields(lower(title)), "-")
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
