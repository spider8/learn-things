// Faça compilar: o laço declara uma variável que não usa.

package main

// Spaces conta quantos espaços o texto tem.
func Spaces(s string) int {
	n := 0
	for i, r := range s {
		if r == ' ' {
			n++
		}
	}
	return n
}
