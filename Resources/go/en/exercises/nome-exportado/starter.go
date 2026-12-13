// Make it compile: the names in the strings package start with a capital letter.

package main

import "strings"

// Clean trims the spaces at both ends and returns the text in lowercase.
func Clean(text string) string {
	return strings.toLower(strings.trimSpace(text))
}
