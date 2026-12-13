package main

import "strings"

// Esquece de juntar maiúsculas e minúsculas.
func ContarPalavras(texto string) map[string]int {
	contagem := map[string]int{}
	for _, p := range strings.Fields(texto) {
		contagem[p]++
	}
	return contagem
}
