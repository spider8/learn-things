package main

// Spaces counts how many spaces the string has.
func Spaces(s string) int {
	n := 0
	for r := range s {
		if r == ' ' {
			n++
		}
	}
	return n
}
