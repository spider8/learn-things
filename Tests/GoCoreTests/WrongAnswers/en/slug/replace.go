package main

import "strings"

// Replaces each space with a hyphen: repeated spaces become repeated hyphens.
func Slug(title string) string {
	return strings.ReplaceAll(strings.ToLower(strings.TrimSpace(title)), " ", "-")
}
