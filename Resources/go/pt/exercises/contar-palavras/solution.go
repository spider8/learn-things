package main

import "strings"

// ContarPalavras devolve quantas vezes cada palavra, em minúsculas, aparece no texto.
func ContarPalavras(texto string) map[string]int {
	contagem := map[string]int{}
	for _, p := range strings.Fields(texto) {
		contagem[strings.ToLower(p)]++
	}
	return contagem
}
