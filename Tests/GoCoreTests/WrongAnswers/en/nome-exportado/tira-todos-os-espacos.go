package main

import "strings"

// Clean trims the spaces at both ends and returns the text in lowercase.
func Clean(text string) string {
	return strings.ToLower(strings.ReplaceAll(text, " ", ""))
}
