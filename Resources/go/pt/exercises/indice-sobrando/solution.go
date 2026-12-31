package main

// Spaces conta quantos espaços o texto tem.
func Spaces(s string) int {
	n := 0
	for _, r := range s {
		if r == ' ' {
			n++
		}
	}
	return n
}
