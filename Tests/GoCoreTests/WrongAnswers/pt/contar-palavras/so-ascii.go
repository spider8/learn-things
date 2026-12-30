package main

import "strings"

// ContarPalavras devolve quantas vezes cada palavra, em minúsculas, aparece no texto.
func ContarPalavras(texto string) map[string]int {
	contagem := map[string]int{}
	for _, p := range strings.Fields(texto) {
		contagem[minuscula(p)]++
	}
	return contagem
}

func minuscula(s string) string {
	b := []byte(s)
	for i, c := range b {
		if c >= 'A' && c <= 'Z' {
			b[i] = c + 'a' - 'A'
		}
	}
	return string(b)
}
