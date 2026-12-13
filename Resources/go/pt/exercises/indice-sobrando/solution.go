package main

// Espacos conta quantos espaços o texto tem.
func Espacos(s string) int {
	n := 0
	for _, r := range s {
		if r == ' ' {
			n++
		}
	}
	return n
}
