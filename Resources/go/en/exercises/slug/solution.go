package main

import "strings"

// Slug returns the title in lowercase, with the words separated by hyphens.
func Slug(title string) string {
	return strings.Join(strings.Fields(strings.ToLower(title)), "-")
}
